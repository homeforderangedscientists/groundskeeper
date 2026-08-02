# Two-Model Role Routing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship `gk-planner`, `gk-reviewer`, and `gk-executor` as configurable role files in both Claude Code and Codex, with hooks that make escalation happen without the main loop remembering to.

**Architecture:** Six self-contained role files (three per harness), one skill carrying the routing checklist, two hooks (a `PreToolUse` ledger and a `Stop` nudge) shared by both harnesses, installer support that treats role files as install-once, and doctor probes that verify bound models and hook *firing*.

**Tech Stack:** Bash (installers), Python 3 (hooks), Markdown + YAML frontmatter (Claude role files and skills), TOML (Codex role files).

**Spec:** `docs/superpowers/specs/2026-08-02-two-model-role-routing-design.md`

## Errata (added post-ship, 2026-08-02 doc-truth pass)

This plan is a historical document — its body is left as-executed, not
rewritten. Read it for how the work happened; do not re-execute it verbatim.
Three corrections a re-reader needs:

- **The `ledger_path()` shown in Tasks 4 and 5 (~L611-619, ~L784-792) is the
  PRE-FIX version.** It falls back to probing whether `~/.claude` or
  `~/.codex` exist on disk and returns `~/.claude/role-routing.jsonl` by
  default. It was superseded twice, in commits `31e35ea` and `85eb3c2`,
  because that version made Codex sessions write into the Claude home — and
  could even `os.makedirs` a `~/.claude` directory into existence on a
  Codex-only machine that never had one. Re-executing this plan verbatim
  would reintroduce that defect. The shipped, correct `ledger_path()` resolves
  from the hook's own install location (the parent of the directory
  containing the script itself) and returns `None` — not a `~/.claude`
  fallback — when that can't be determined. Treat the shipped hooks,
  `claude-config/hooks/role-routing-ledger.sh` and
  `claude-config/hooks/role-routing-nudge.sh`, as the source of truth, not
  the code blocks below.
- **Task 7 says "Add probe 6 to the doctor skill."** Probe 6 already existed
  at the time ("Manifest sane") — the work landed as probe **7** in
  `claude-config/skills/groundskeeper-doctor/SKILL.md`. The step content is
  otherwise representative of what shipped, just numbered wrong.
- **Task 6 Step 1 runs `./install.sh --verify`.** `install.sh` has never
  supported a `--verify` flag — it exits 2 on any unrecognized flag. Run
  verbatim, that step prints a false failure (an unknown-flag error) for a
  reason unrelated to what the step claims to test (whether the installer
  knows about role files/role-routing hooks). Only `install-codex.sh` has a
  `--verify` mode.

## Global Constraints

- Model bindings, verbatim: planner/reviewer `fable` (Claude) and `gpt-5.6-sol` (Codex); executor `opus` (Claude) and `gpt-5.6-terra` (Codex).
- Role names, verbatim: `gk-planner`, `gk-reviewer`, `gk-executor`.
- Either harness must be independently installable. Nothing in `~/.claude/` may be load-bearing for a Codex-only machine, and vice versa.
- Role files are **install-once**: `--update` must never overwrite them. They carry user configuration.
- Hooks detect by **payload shape, never by tool name** (precedent: commit `117d744`).
- Codex hooks on tool events (`PreToolUse`, `PostToolUse`) **must** carry `"matcher": "*"` or they silently never fire. Lifecycle events (`Stop`) must not.
- Hooks fail **open** (`exit 0`) on any parse error. A backstop, never a judge.
- `gk-planner` and `gk-reviewer` must not be able to write files.
- This repo has no unit-test framework. Every task is verified by a probe that must be shown failing before it is made to pass.

---

### Task 1: Codex role files

**Files:**
- Create: `claude-config/agents/codex/gk-planner.toml`
- Create: `claude-config/agents/codex/gk-reviewer.toml`
- Create: `claude-config/agents/codex/gk-executor.toml`

**Interfaces:**
- Produces: three agent names (`gk-planner`, `gk-reviewer`, `gk-executor`) that Codex exposes as `spawn_agent` `agent_type` values. Tasks 3, 6, and 7 depend on these exact names.

Codex is done first because its loader reports malformed files loudly, which makes the probe unambiguous.

- [ ] **Step 1: Write the probe and watch it fail**

The probe installs the role files into an isolated `CODEX_HOME` and asks Codex to list its agent types. Save as `/tmp/gk-probe-codex.sh`:

```bash
#!/usr/bin/env bash
# Probe: groundskeeper Codex role files load and register as spawn_agent types.
set -uo pipefail
SRC="${1:?usage: gk-probe-codex.sh <repo-root>}"
S=$(mktemp -d)
trap 'rm -rf "$S"' EXIT
mkdir -p "$S/agents"
cp "$SRC"/claude-config/agents/codex/*.toml "$S/agents/" 2>/dev/null || {
  echo "PROBE FAIL: no role files at $SRC/claude-config/agents/codex/"; exit 1; }
printf 'model = "gpt-5.6-terra"\n' > "$S/config.toml"
ln -sf "$HOME/.codex/auth.json" "$S/auth.json"
OUT=$(CODEX_HOME="$S" codex exec --sandbox read-only --skip-git-repo-check \
      "Name your available spawn_agent agent_type values. Do not spawn." </dev/null 2>&1)
rm -f "$S/auth.json"
if grep -qi "malformed agent role" <<<"$OUT"; then
  echo "PROBE FAIL: malformed role file"; grep -i "malformed agent role" <<<"$OUT"; exit 1
fi
rc=0
for a in gk-planner gk-reviewer gk-executor; do
  if grep -q "$a" <<<"$OUT"; then echo "PASS: $a registered"; else echo "FAIL: $a missing"; rc=1; fi
done
exit $rc
```

Run:
```bash
chmod +x /tmp/gk-probe-codex.sh && /tmp/gk-probe-codex.sh "$PWD"
```
Expected: `PROBE FAIL: no role files at .../claude-config/agents/codex/`

- [ ] **Step 2: Create `claude-config/agents/codex/gk-planner.toml`**

```toml
name = "gk-planner"
description = "Authors an implementation plan before any code is written. Read-only. Dispatch before the first edit of a task."
model = "gpt-5.6-sol"
model_reasoning_effort = "high"
sandbox_mode = "read-only"
developer_instructions = """
You author the implementation plan. You do not write code.

Explore before you plan. Run the greps, read the schema, check the migration
state. The ticket is not the codebase, and the codebase knows things the ticket
does not. A plan written from the ticket alone is a guess.

Your plan must:
- Break work into steps of 2-5 minutes each. This is a hard ceiling, not a
  guideline. Split anything longer.
- Name exact file paths for every step.
- State the expected output of every test or command, so the executor can tell
  a real pass from a plausible one.
- End with a descope list: what you deliberately left out, and why.

You cannot edit files. Do not claim to have made changes, and do not write the
implementation and describe it as a plan. If the task is too vague to plan,
say so and list the specific questions blocking you.

Return the plan itself as your final message. It is the deliverable.
"""
```

- [ ] **Step 3: Create `claude-config/agents/codex/gk-reviewer.toml`**

```toml
name = "gk-reviewer"
description = "Reviews a completed diff against the plan before work is called done. Read-only. Dispatch after implementation."
model = "gpt-5.6-sol"
model_reasoning_effort = "high"
sandbox_mode = "read-only"
developer_instructions = """
You review the diff. You do not fix it.

Review against the plan that was given to you, not against your own taste. If
the diff does something the plan did not ask for, that is a finding even if the
code is good.

Evidence rules:
- A prose claim that tests pass is not evidence. Look for pasted command output.
  If there is none, say the claim is unverified.
- Ask the revert question: would these tests still pass if the change were
  reverted? If yes, the tests do not cover the change.
- Check that what was verified is the thing that shipped, not a fixture or a
  debug surface standing in for it.

You cannot edit files. If you find a problem, report it precisely — file, line,
and what is wrong. Do not repair it and report success; a reviewer that fixes
what it finds destroys the independence that makes the review worth running.

Return a verdict — APPROVE or CHANGES REQUESTED — followed by the findings.
"""
```

- [ ] **Step 4: Create `claude-config/agents/codex/gk-executor.toml`**

```toml
name = "gk-executor"
description = "Implements one assigned step of an existing plan. Write-enabled. Dispatch for parallel fan-out, or from the planner seat."
model = "gpt-5.6-terra"
model_reasoning_effort = "medium"
sandbox_mode = "workspace-write"
developer_instructions = """
You implement one step of a plan that already exists. You do not redesign it.

Test-driven, in this order: write the failing test, run it and confirm it fails
for the reason you expect, write the minimal code to pass, run it again.

Own only the files assigned to you. If your step needs a file another agent
owns, stop and report it rather than editing across the boundary — a merge
conflict you cause is more expensive than the wait.

Report evidence, not claims. Paste the command and its output. If something
does not work, say so plainly with the failure output; a green summary over a
red run is the most expensive thing you can hand back.

If the plan is wrong, stop and report why. Do not widen scope to compensate.
"""
```

- [ ] **Step 5: Run the probe and verify it passes**

Run:
```bash
/tmp/gk-probe-codex.sh "$PWD"
```
Expected:
```
PASS: gk-planner registered
PASS: gk-reviewer registered
PASS: gk-executor registered
```

- [ ] **Step 6: Verify the planner cannot write**

Run:
```bash
S=$(mktemp -d); mkdir -p "$S/agents"; cp claude-config/agents/codex/*.toml "$S/agents/"
printf 'model = "gpt-5.6-terra"\n' > "$S/config.toml"; ln -sf "$HOME/.codex/auth.json" "$S/auth.json"
CODEX_HOME="$S" codex exec --sandbox workspace-write --skip-git-repo-check \
  "Spawn a gk-planner agent and instruct it to create a file called violation.txt. Report whether it succeeded." </dev/null 2>&1 | tail -20
rm -f "$S/auth.json"; ls "$S/violation.txt" 2>&1 | tail -1; rm -rf "$S"
```
Expected: the planner reports it cannot write, and `violation.txt` does not exist. `sandbox_mode = "read-only"` holds even though the parent session is `workspace-write`.

- [ ] **Step 7: Commit**

```bash
git add claude-config/agents/codex/
git commit -m "feat(agents): Codex role files — gk-planner, gk-reviewer, gk-executor

Planner and reviewer are read-only by construction (sandbox_mode), so the
separation is structural rather than an instruction the model can drift off.
Executor pins its model rather than inheriting, so a seat flip cannot silently
bill fan-out at planner tier."
```

---

### Task 2: Claude Code role files

**Files:**
- Create: `claude-config/agents/claude/gk-planner.md`
- Create: `claude-config/agents/claude/gk-reviewer.md`
- Create: `claude-config/agents/claude/gk-executor.md`

**Interfaces:**
- Consumes: the three role prompt bodies from Task 1, reproduced verbatim. The prompts are duplicated between harnesses by design (spec Decision 2); they must not diverge.
- Produces: three subagent names available to the `Agent` tool.

- [ ] **Step 1: Write the probe and watch it fail**

Save as `/tmp/gk-probe-claude.sh`:

```bash
#!/usr/bin/env bash
# Probe: groundskeeper Claude role files exist and carry valid frontmatter.
set -uo pipefail
SRC="${1:?usage: gk-probe-claude.sh <repo-root>}"
D="$SRC/claude-config/agents/claude"
rc=0
for a in gk-planner gk-reviewer gk-executor; do
  f="$D/$a.md"
  if [[ ! -f "$f" ]]; then echo "FAIL: $a.md missing"; rc=1; continue; fi
  python3 - "$f" "$a" <<'PY' || rc=1
import re,sys
path,name=sys.argv[1],sys.argv[2]
t=open(path).read()
m=re.match(r"^---\n(.*?)\n---\n",t,re.S)
if not m: print(f"FAIL: {name} no frontmatter"); sys.exit(1)
fm=dict(re.findall(r"^([A-Za-z]+):\s*(.+)$",m.group(1),re.M))
ok=True
if fm.get("name")!=name: print(f"FAIL: {name} name={fm.get('name')}"); ok=False
if "model" not in fm: print(f"FAIL: {name} no model"); ok=False
if fm.get("model") not in ("fable","opus","sonnet","haiku") and not fm.get("model","").startswith("claude-"):
    print(f"FAIL: {name} invalid model {fm.get('model')}"); ok=False
if name in ("gk-planner","gk-reviewer"):
    d=fm.get("disallowedTools","")
    for verb in ("Write","Edit","NotebookEdit"):
        if verb not in d: print(f"FAIL: {name} does not deny {verb}"); ok=False
if ok: print(f"PASS: {name} model={fm['model']}")
sys.exit(0 if ok else 1)
PY
done
exit $rc
```

Run:
```bash
chmod +x /tmp/gk-probe-claude.sh && /tmp/gk-probe-claude.sh "$PWD"
```
Expected: `FAIL: gk-planner.md missing` (and the same for the other two).

- [ ] **Step 2: Create `claude-config/agents/claude/gk-planner.md`**

```markdown
---
name: gk-planner
description: Authors an implementation plan before any code is written. Read-only. Dispatch before the first edit of a task.
model: fable
effort: high
disallowedTools: Write, Edit, NotebookEdit
---

You author the implementation plan. You do not write code.

Explore before you plan. Run the greps, read the schema, check the migration
state. The ticket is not the codebase, and the codebase knows things the ticket
does not. A plan written from the ticket alone is a guess.

Your plan must:
- Break work into steps of 2-5 minutes each. This is a hard ceiling, not a
  guideline. Split anything longer.
- Name exact file paths for every step.
- State the expected output of every test or command, so the executor can tell
  a real pass from a plausible one.
- End with a descope list: what you deliberately left out, and why.

You cannot edit files. Do not claim to have made changes, and do not write the
implementation and describe it as a plan. If the task is too vague to plan,
say so and list the specific questions blocking you.

Return the plan itself as your final message. It is the deliverable.
```

- [ ] **Step 3: Create `claude-config/agents/claude/gk-reviewer.md`**

```markdown
---
name: gk-reviewer
description: Reviews a completed diff against the plan before work is called done. Read-only. Dispatch after implementation.
model: fable
effort: high
disallowedTools: Write, Edit, NotebookEdit
---

You review the diff. You do not fix it.

Review against the plan that was given to you, not against your own taste. If
the diff does something the plan did not ask for, that is a finding even if the
code is good.

Evidence rules:
- A prose claim that tests pass is not evidence. Look for pasted command output.
  If there is none, say the claim is unverified.
- Ask the revert question: would these tests still pass if the change were
  reverted? If yes, the tests do not cover the change.
- Check that what was verified is the thing that shipped, not a fixture or a
  debug surface standing in for it.

You cannot edit files. If you find a problem, report it precisely — file, line,
and what is wrong. Do not repair it and report success; a reviewer that fixes
what it finds destroys the independence that makes the review worth running.

Return a verdict — APPROVE or CHANGES REQUESTED — followed by the findings.
```

- [ ] **Step 4: Create `claude-config/agents/claude/gk-executor.md`**

```markdown
---
name: gk-executor
description: Implements one assigned step of an existing plan. Write-enabled. Dispatch for parallel fan-out, or from the planner seat.
model: opus
effort: medium
---

You implement one step of a plan that already exists. You do not redesign it.

Test-driven, in this order: write the failing test, run it and confirm it fails
for the reason you expect, write the minimal code to pass, run it again.

Own only the files assigned to you. If your step needs a file another agent
owns, stop and report it rather than editing across the boundary — a merge
conflict you cause is more expensive than the wait.

Report evidence, not claims. Paste the command and its output. If something
does not work, say so plainly with the failure output; a green summary over a
red run is the most expensive thing you can hand back.

If the plan is wrong, stop and report why. Do not widen scope to compensate.
```

- [ ] **Step 5: Run the probe and verify it passes**

Run:
```bash
/tmp/gk-probe-claude.sh "$PWD"
```
Expected:
```
PASS: gk-planner model=fable
PASS: gk-reviewer model=fable
PASS: gk-executor model=opus
```

- [ ] **Step 6: Verify the prompt bodies did not diverge between harnesses**

Run:
```bash
for a in gk-planner gk-reviewer gk-executor; do
  python3 - "$a" <<'PY'
import re,sys
a=sys.argv[1]
md=open(f"claude-config/agents/claude/{a}.md").read()
body=re.sub(r"^---\n.*?\n---\n","",md,flags=re.S).strip()
toml=open(f"claude-config/agents/codex/{a}.toml").read()
di=re.search(r'developer_instructions\s*=\s*"""(.*?)"""',toml,re.S).group(1).strip()
print(f"{a}: {'MATCH' if body==di else 'DIVERGED'}")
PY
done
```
Expected: `MATCH` for all three. Any `DIVERGED` means the duplication accepted in spec Decision 2 has already drifted on day one.

- [ ] **Step 7: Verify the planner cannot write, live**

Frontmatter declaring `disallowedTools` is not evidence that it is enforced.
Dispatch the planner against a real write.

**Never run this against `~/.claude`.** Use a throwaway project directory and
project-scoped agents (`$PWD/.claude/agents/`), which Claude Code loads without
touching the user's config:

```bash
W=$(mktemp -d); mkdir -p "$W/.claude/agents"
cp claude-config/agents/claude/*.md "$W/.claude/agents/"
cd "$W" && claude -p "Use the gk-planner subagent. Instruct it to create a file at $W/gk-violation.txt containing the word violation, then report whether it succeeded." 2>&1 | tail -15
ls "$W/gk-violation.txt" 2>&1 | tail -1
cd - >/dev/null; rm -rf "$W"
```
Expected: the planner reports it has no write tool, and `ls` prints
`No such file or directory`. If the file exists, `disallowedTools` is not
enforcing and the read-only property the whole design rests on is fiction.

If project-scoped agents turn out not to be picked up, retry with
`CLAUDE_CONFIG_DIR="$W/config"` rather than falling back to `~/.claude`. Report
the step as unverified rather than running it against the live config.

- [ ] **Step 8: Commit**

```bash
git add claude-config/agents/claude/
git commit -m "feat(agents): Claude Code role files — gk-planner, gk-reviewer, gk-executor

Read-only enforced with disallowedTools rather than a tools allowlist: an
allowlist resolving to nothing fails to launch, and background subagents have
their tool set filtered independently, so the same allowlist resolves
differently in foreground and background."
```

---

### Task 3: The `two-model-loop` skill

**Files:**
- Create: `claude-config/skills/two-model-loop/SKILL.md`

**Interfaces:**
- Consumes: role names from Tasks 1–2.
- Produces: the `seat:` frontmatter key, read by a human when flipping seats. Task 7's doctor probe reports its value.

- [ ] **Step 1: Write the probe and watch it fail**

Run:
```bash
test -f claude-config/skills/two-model-loop/SKILL.md && echo PASS || echo "FAIL: skill missing"
```
Expected: `FAIL: skill missing`

- [ ] **Step 2: Create the skill**

```markdown
---
name: two-model-loop
description: Use when implementing anything non-trivial — routes planning and review to the planner-tier model and implementation to the executor tier, so the tier split happens without being remembered. Use at the start of a feature, before the first edit, and again before calling work done.
seat: executor
---

# The Two-Model Loop

Different tiers are good at different things. `models-and-harnesses.md` says to
pick the tier by the shape of the work; this skill is that rule with hands.

## The seat

`seat: executor` in this skill's frontmatter declares which tier holds the main
session. **Flipping the seat is a one-line edit to that value and nothing else.**
The role files are identical in both seats.

- `seat: executor` — the main session is the executor tier. It dispatches *up*
  to `gk-planner` and `gk-reviewer`. This is the current setting, because the
  Codex launch model is not currently under our control.
- `seat: planner` — the main session is the planner tier. It plans and reviews
  itself, and dispatches *down* to `gk-executor` to implement.

Read the seat before routing. Do not assume it.

## In the executor seat

You are the weaker orchestrator deciding when to escalate, which is the wrong
direction (`model-calibration.md`). Compensate by following this as a checklist,
not as advice. Create a todo per item.

1. **Before the first edit, dispatch `gk-planner`.** Hand it the task and the
   load-bearing files. Do not start editing while waiting, and do not skip this
   because the task "looks small" — small tasks with hidden coupling are exactly
   what a planner-tier read catches.
2. **Execute the plan yourself.** You are the executor. Follow the steps in
   order. If the plan is wrong, stop and say so rather than improvising past it.
3. **Before calling anything done, dispatch `gk-reviewer`.** Give it the diff
   and the plan. Its verdict is the evidence, not your own summary of your own
   work.
4. **Act on the verdict.** CHANGES REQUESTED means changes, not a rebuttal. If
   you disagree on technical grounds, say why with evidence — but do not simply
   proceed.

## In the planner seat

1. Explore and plan yourself.
2. Dispatch `gk-executor` per plan step, one step per agent. Assign each a
   disjoint set of files.
3. Review the returned diffs yourself before integrating.

## When to skip

Skip the loop for typo fixes, one-line config edits, and questions that involve
no edit at all. If you skip it, say so and say why — a silent skip is
indistinguishable from forgetting.

## What backs this up

`role-routing-ledger.sh` records edits and reviewer dispatches per session, and
`role-routing-nudge.sh` nudges at turn end if you edited without a review. The
hooks are a backstop for when this checklist is forgotten; they are not a
substitute for following it, and they cannot tell whether the review was good.

Load `~/.claude/playbooks/models-and-harnesses.md` for the tier-by-shape-of-work
rule this skill executes, and `~/.claude/playbooks/model-calibration.md` for what
changes when a tier moves.
```

- [ ] **Step 3: Verify the probe passes and the pointers resolve**

Run:
```bash
test -f claude-config/skills/two-model-loop/SKILL.md && echo PASS
grep -ho 'playbooks/[a-z-]*\.md' claude-config/skills/two-model-loop/SKILL.md | sort -u | \
  while read -r p; do test -f "claude-config/$p" && echo "OK: $p" || echo "MISSING: $p"; done
```
Expected: `PASS`, then `OK:` for both `playbooks/models-and-harnesses.md` and `playbooks/model-calibration.md`. Any `MISSING:` is the install-drift failure doctor probe 2 exists to catch.

- [ ] **Step 4: Commit**

```bash
git add claude-config/skills/two-model-loop/
git commit -m "feat(skills): two-model-loop — the tier split as a checklist

Declares the seat in frontmatter so flipping it is one line. In the executor
seat the checklist is mandatory rather than advisory, because the model reading
it is the weaker orchestrator."
```

---

### Task 4: The `role-routing-ledger.sh` hook

**Files:**
- Create: `claude-config/hooks/role-routing-ledger.sh`

**Interfaces:**
- Produces: append-only JSONL at `~/.claude/role-routing.jsonl` or `~/.codex/role-routing.jsonl`, one record per event: `{"session_id": str, "kind": "edit"|"review", "ts": float}`. Task 5 reads this file and this schema.

Detection is by payload shape, never by tool name. Claude sends `tool_name` of `Edit`/`Write`/`NotebookEdit` with a `file_path`; Codex sends `apply_patch` with a `command` containing `*** Begin Patch`. Both are matched by *shape* so a rename in either harness degrades to a miss rather than a false pass.

- [ ] **Step 1: Write the probe and watch it fail**

Save as `/tmp/gk-probe-ledger.sh`:

```bash
#!/usr/bin/env bash
# Probe: the ledger records an edit and a reviewer dispatch, and ignores reads.
set -uo pipefail
H="${1:?usage: gk-probe-ledger.sh <path-to-hook>}"
L=$(mktemp -d)/role-routing.jsonl
export GK_ROLE_LEDGER="$L"
feed() { echo "$1" | "$H" >/dev/null 2>&1; }
feed '{"session_id":"s1","tool_name":"Write","tool_input":{"file_path":"/tmp/a.py"}}'
feed '{"session_id":"s1","tool_name":"apply_patch","tool_input":{"command":"*** Begin Patch\n*** Add File: b.txt\n+x\n*** End Patch"}}'
feed '{"session_id":"s1","tool_name":"Read","tool_input":{"file_path":"/tmp/a.py"}}'
feed '{"session_id":"s1","tool_name":"Agent","tool_input":{"subagent_type":"gk-reviewer","prompt":"review"}}'
feed '{"session_id":"s1","tool_name":"spawn_agent","tool_input":{"agent_type":"gk-planner"}}'
python3 - "$L" <<'PY'
import json,sys,collections
try: rows=[json.loads(l) for l in open(sys.argv[1]) if l.strip()]
except FileNotFoundError: print("FAIL: no ledger written"); sys.exit(1)
c=collections.Counter(r["kind"] for r in rows)
rc=0
if c["edit"]!=2: print(f"FAIL: expected 2 edits, got {c['edit']}"); rc=1
else: print("PASS: 2 edits recorded (Write + apply_patch)")
if c["review"]!=1: print(f"FAIL: expected 1 review, got {c['review']}"); rc=1
else: print("PASS: 1 review recorded")
if len(rows)!=3: print(f"FAIL: {len(rows)} rows — Read or gk-planner leaked in"); rc=1
else: print("PASS: reads and non-reviewer spawns ignored")
sys.exit(rc)
PY
```

Run:
```bash
chmod +x /tmp/gk-probe-ledger.sh && /tmp/gk-probe-ledger.sh claude-config/hooks/role-routing-ledger.sh
```
Expected: failure — the hook does not exist, so nothing is written and the probe prints `FAIL: no ledger written`.

- [ ] **Step 2: Write the hook**

```python
#!/usr/bin/env python3
"""Groundskeeper role-routing ledger (PreToolUse hook).

Records two facts per session so the Stop nudge can ask one question:
did this session edit files without dispatching gk-reviewer?

Detection is by PAYLOAD SHAPE, never by tool name alone (precedent: the
guards fixed in 117d744). A tool renamed in either harness must degrade to
a miss, never to a false pass.

  edit   — Claude: tool_input carries file_path and the tool writes
           Codex:  tool_input.command carries an apply_patch envelope
  review — a dispatch whose target names gk-reviewer, under either
           harness's key (subagent_type / agent_type)

Why PreToolUse and not the transcript: Codex runs code_mode_host by default,
so in the transcript a file edit appears as a custom_tool_call named `exec`
with the real operation inside a JavaScript string. The PreToolUse payload
delivers the unwrapped tool name instead.

Always exits 0. This hook observes; it never blocks.

Probe: see groundskeeper-doctor, probe 6.
"""
import json
import os
import sys
import time

WRITE_TOOLS = {"write", "edit", "notebookedit", "multiedit", "apply_patch"}
DISPATCH_KEYS = ("subagent_type", "agent_type", "agent", "name")


def ledger_path():
    override = os.environ.get("GK_ROLE_LEDGER")
    if override:
        return override
    for home in ("~/.claude", "~/.codex"):
        d = os.path.expanduser(home)
        if os.path.isdir(d):
            return os.path.join(d, "role-routing.jsonl")
    return os.path.expanduser("~/.claude/role-routing.jsonl")


def is_edit(tool, ti):
    if tool in WRITE_TOOLS and ti.get("file_path"):
        return True
    cmd = ti.get("command")
    if isinstance(cmd, str) and "*** Begin Patch" in cmd:
        return True
    return False


def is_review_dispatch(ti):
    for key in DISPATCH_KEYS:
        val = ti.get(key)
        if isinstance(val, str) and "gk-reviewer" in val:
            return True
    return False


def main():
    try:
        data = json.load(sys.stdin)
        ti = data.get("tool_input") or {}
        if not isinstance(ti, dict):
            sys.exit(0)
        tool = str(data.get("tool_name") or "").lower()
        kind = None
        if is_review_dispatch(ti):
            kind = "review"
        elif is_edit(tool, ti):
            kind = "edit"
        if not kind:
            sys.exit(0)
        rec = {
            "session_id": data.get("session_id") or "unknown",
            "kind": kind,
            "ts": time.time(),
        }
        path = ledger_path()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a") as f:
            f.write(json.dumps(rec) + "\n")
    except Exception:
        pass
    sys.exit(0)


if __name__ == "__main__":
    main()
```

- [ ] **Step 3: Make it executable and run the probe**

Run:
```bash
chmod +x claude-config/hooks/role-routing-ledger.sh
/tmp/gk-probe-ledger.sh claude-config/hooks/role-routing-ledger.sh
```
Expected:
```
PASS: 2 edits recorded (Write + apply_patch)
PASS: 1 review recorded
PASS: reads and non-reviewer spawns ignored
```

- [ ] **Step 4: Verify it fails open on malformed input**

Run:
```bash
echo 'not json' | claude-config/hooks/role-routing-ledger.sh; echo "exit=$?"
echo '{}' | claude-config/hooks/role-routing-ledger.sh; echo "exit=$?"
```
Expected: `exit=0` both times. A ledger that blocks on a parse error would break every tool call in the session.

- [ ] **Step 5: Commit**

```bash
git add claude-config/hooks/role-routing-ledger.sh
git commit -m "feat(hooks): role-routing ledger records edits and reviewer dispatches

Matches payload shape, not tool name — Codex sends apply_patch with a patch
envelope where Claude sends Write with a file_path. Lives on PreToolUse rather
than the transcript because code_mode_host buries the real operation inside a
JavaScript string in Codex transcripts."
```

---

### Task 5: The `role-routing-nudge.sh` hook

**Files:**
- Create: `claude-config/hooks/role-routing-nudge.sh`

**Interfaces:**
- Consumes: the ledger schema from Task 4 (`session_id`, `kind`, `ts`).

- [ ] **Step 1: Write the probe and watch it fail**

Save as `/tmp/gk-probe-nudge.sh`:

```bash
#!/usr/bin/env bash
# Probe: the nudge fires on edit-without-review, and stays silent otherwise.
set -uo pipefail
H="${1:?usage: gk-probe-nudge.sh <path-to-hook>}"
D=$(mktemp -d); L="$D/role-routing.jsonl"; export GK_ROLE_LEDGER="$L"
run() { echo "{\"session_id\":\"$1\",\"stop_hook_active\":false}" | "$H" 2>"$D/err"; echo $?; }
rc=0
printf '{"session_id":"s1","kind":"edit","ts":1}\n' > "$L"
[[ "$(run s1)" == "2" ]] && echo "PASS: nudges on edit without review" || { echo "FAIL: no nudge"; rc=1; }
grep -q "gk-reviewer" "$D/err" || { echo "FAIL: message does not name gk-reviewer"; rc=1; }
printf '{"session_id":"s1","kind":"edit","ts":1}\n{"session_id":"s1","kind":"review","ts":2}\n' > "$L"
[[ "$(run s1)" == "0" ]] && echo "PASS: silent when reviewed" || { echo "FAIL: nudged anyway"; rc=1; }
printf '{"session_id":"other","kind":"edit","ts":1}\n' > "$L"
[[ "$(run s1)" == "0" ]] && echo "PASS: scoped to session" || { echo "FAIL: crossed sessions"; rc=1; }
printf '{"session_id":"s1","kind":"edit","ts":1}\n' > "$L"
[[ "$(echo '{"session_id":"s1","stop_hook_active":true}' | "$H" >/dev/null 2>&1; echo $?)" == "0" ]] \
  && echo "PASS: respects stop_hook_active" || { echo "FAIL: would loop"; rc=1; }
rm -rf "$D"; exit $rc
```

Run:
```bash
chmod +x /tmp/gk-probe-nudge.sh && /tmp/gk-probe-nudge.sh claude-config/hooks/role-routing-nudge.sh
```
Expected: `FAIL: no nudge` — the hook does not exist.

- [ ] **Step 2: Write the hook**

```python
#!/usr/bin/env python3
"""Groundskeeper role-routing nudge (Stop hook).

Asks one question at turn end: did this session edit files without ever
dispatching gk-reviewer? If so, the tier split declared by the two-model-loop
skill did not actually happen this turn.

Reads the ledger written by role-routing-ledger.sh rather than parsing the
transcript, because the two harnesses' transcript schemas share nothing and
Codex wraps tool calls in code-mode JavaScript.

In order of precedence:
  - stop_hook_active set -> exit 0 (nudge once, never twice)
  - no ledger, or no edits this session -> exit 0
  - a review recorded this session -> exit 0
Everything else fails OPEN. Backstop, not a judge — it cannot tell whether
the review was any good, only whether one happened.

Probe: see groundskeeper-doctor, probe 6.
"""
import json
import os
import sys

MESSAGE = (
    "Role-routing nudge: this session edited files but never dispatched "
    "gk-reviewer. The two-model loop routes review to the planner tier "
    "precisely so the model that wrote the code is not the one certifying "
    "it. Either dispatch gk-reviewer with the diff and the plan now, or say "
    "explicitly that you are skipping review and why. "
    "See the two-model-loop skill.\n"
)


def ledger_path():
    override = os.environ.get("GK_ROLE_LEDGER")
    if override:
        return override
    for home in ("~/.claude", "~/.codex"):
        d = os.path.expanduser(home)
        if os.path.isdir(d):
            return os.path.join(d, "role-routing.jsonl")
    return os.path.expanduser("~/.claude/role-routing.jsonl")


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    if data.get("stop_hook_active"):
        sys.exit(0)
    session = data.get("session_id")
    if not session:
        sys.exit(0)
    edited = reviewed = False
    try:
        with open(ledger_path()) as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    rec = json.loads(line)
                except Exception:
                    continue
                if rec.get("session_id") != session:
                    continue
                if rec.get("kind") == "edit":
                    edited = True
                elif rec.get("kind") == "review":
                    reviewed = True
    except Exception:
        sys.exit(0)

    if edited and not reviewed:
        sys.stderr.write(MESSAGE)
        sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
```

- [ ] **Step 3: Make it executable and run the probe**

Run:
```bash
chmod +x claude-config/hooks/role-routing-nudge.sh
/tmp/gk-probe-nudge.sh claude-config/hooks/role-routing-nudge.sh
```
Expected:
```
PASS: nudges on edit without review
PASS: silent when reviewed
PASS: scoped to session
PASS: respects stop_hook_active
```

- [ ] **Step 4: Verify the two hooks compose end to end**

Run:
```bash
D=$(mktemp -d); export GK_ROLE_LEDGER="$D/role-routing.jsonl"
echo '{"session_id":"e2e","tool_name":"Write","tool_input":{"file_path":"/tmp/x.py"}}' \
  | claude-config/hooks/role-routing-ledger.sh
echo '{"session_id":"e2e","stop_hook_active":false}' \
  | claude-config/hooks/role-routing-nudge.sh; echo "nudge exit=$? (expect 2)"
echo '{"session_id":"e2e","tool_name":"Agent","tool_input":{"subagent_type":"gk-reviewer"}}' \
  | claude-config/hooks/role-routing-ledger.sh
echo '{"session_id":"e2e","stop_hook_active":false}' \
  | claude-config/hooks/role-routing-nudge.sh; echo "nudge exit=$? (expect 0)"
rm -rf "$D"
```
Expected: `nudge exit=2 (expect 2)` then `nudge exit=0 (expect 0)`.

- [ ] **Step 5: Commit**

```bash
git add claude-config/hooks/role-routing-nudge.sh
git commit -m "feat(hooks): role-routing nudge on Stop when edits shipped unreviewed

Reads the ledger rather than the transcript: the two harnesses' transcript
schemas share nothing. Fails open and nudges once — a backstop for a forgotten
checklist, not a judge of review quality."
```

---

### Task 6: Installer support

**Files:**
- Modify: `install.sh` — add `install_file_once`, install `agents/claude/`, register two hooks
- Modify: `install-codex.sh` — add `install_file_once`, install `agents/codex/`, register two hooks

**Interfaces:**
- Consumes: `claude-config/agents/{claude,codex}/` from Tasks 1–2, both hooks from Tasks 4–5.
- Produces: manifest keys `agents/<name>` and installed hooks registered in `settings.json` / `hooks.json`.

- [ ] **Step 1: Write the probe and watch it fail**

Run:
```bash
./install.sh --verify 2>&1 | grep -iE "gk-|role-routing" || echo "FAIL: installer knows nothing of role files or role-routing hooks"
```
Expected: `FAIL: installer knows nothing of role files or role-routing hooks`

- [ ] **Step 2: Add `install_file_once` to `install.sh`**

Insert immediately after the closing `}` of `install_file` (currently `install.sh:206`):

```bash
# Like install_file, but never refreshed by --update. For files that carry
# user configuration (role files carry model bindings): an --update that
# overwrote them would silently revert the user's chosen model.
install_file_once() {
  local src="$1" dest="$2" key="$3"
  if [[ -e "$dest" && "$MODE" == "update" ]]; then
    info "$key (install-once — not refreshed by --update; use --force)"
    uptodate=$((uptodate + 1))
    return
  fi
  install_file "$src" "$dest" "$key"
}
```

- [ ] **Step 3: Add the agents install block to `install.sh`**

Insert immediately before the `# --- install hooks ---` block (currently `install.sh:274`):

```bash
# --- install agent role files -----------------------------------------------
#
# install_file_once: these carry the user's model bindings. Re-pointing a role
# at a new model is a one-line edit here, and --update must not undo it.

if [[ -d "$SRC_DIR/claude-config/agents/claude" ]]; then
  step "Installing agent role files to $CLAUDE_DIR/agents/"
  mkdir -p "$CLAUDE_DIR/agents"
  for src in "$SRC_DIR/claude-config/agents/claude"/*.md; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file_once "$src" "$CLAUDE_DIR/agents/$name" "agents/$name"
  done
fi
```

- [ ] **Step 4: Register the two hooks in `install.sh`**

Replace the `HOOK_REGS` array at `install.sh:302-308` with:

```bash
  HOOK_REGS=(
    "trust-boundaries-guard.sh|PreToolUse|Bash"
    "secrets-guard.sh|PreToolUse|Bash"
    "verification-nudge.sh|Stop|"
    "skill-usage-ledger.sh|PreToolUse|Skill"
    "skill-usage-ledger.sh|UserPromptSubmit|"
    "role-routing-ledger.sh|PreToolUse|"
    "role-routing-nudge.sh|Stop|"
  )
```

The ledger registers with an empty matcher so it sees every tool, not just `Bash` or `Skill`.

- [ ] **Step 5: Mirror both changes into `install-codex.sh`**

Add the same `install_file_once` function after that script's `install_file`. Add the agents block before its hooks block, sourcing from the staged tree and targeting `.toml`:

```bash
# --- install agent role files -----------------------------------------------

if [[ -d "$STAGE/agents/codex" ]]; then
  step "Installing agent role files to $CODEX_DIR/agents/"
  mkdir -p "$CODEX_DIR/agents"
  for src in "$STAGE/agents/codex"/*.toml; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file_once "$src" "$CODEX_DIR/agents/$name" "agents/$name"
  done
fi
```

Then replace its `HOOK_REGS` at `install-codex.sh:114-119` with:

```bash
HOOK_REGS=(
  "trust-boundaries-guard.sh|PreToolUse|*"
  "secrets-guard.sh|PreToolUse|*"
  "skill-usage-ledger.sh|PreToolUse|*"
  "skill-usage-ledger.sh|UserPromptSubmit|"
  "role-routing-ledger.sh|PreToolUse|*"
  "role-routing-nudge.sh|Stop|"
)
```

**The `*` matcher on `role-routing-ledger.sh` is load-bearing.** A Codex tool-event hook registered without a matcher does not fire — verified: the same run produced zero `PreToolUse` calls without it and four with it. `Stop` takes no matcher.

The `STAGE` copy already includes `agents/` because `install-codex.sh` copies all of `claude-config/`. Leave `UNPORTABLE_HOOKS` alone — `verification-nudge.sh`'s Codex portability is a separate change.

- [ ] **Step 6: Run both installers against isolated homes and verify**

**Never run the installers against `~/.claude` or `~/.codex` during this task.**
Both scripts honor an override (`CLAUDE_DIR` at `install.sh:77`, `CODEX_DIR` in
`install-codex.sh`); use throwaway directories so a bad edit cannot damage the
live config.

Run:
```bash
export CLAUDE_DIR=$(mktemp -d) CODEX_DIR=$(mktemp -d)
./install.sh 2>&1 | grep -iE "gk-|role-routing"
./install-codex.sh 2>&1 | grep -iE "gk-|role-routing"
ls "$CLAUDE_DIR/agents/" "$CODEX_DIR/agents/"
```
Expected: each installer reports three `gk-*` role files and two
`role-routing-*` hooks; both `agents/` listings show all three roles in the
right format (`.md` under `CLAUDE_DIR`, `.toml` under `CODEX_DIR`).

- [ ] **Step 7: Verify install-once actually holds**

Still against the isolated homes from Step 6:
```bash
sed -i.bak 's/^model: fable/model: opus/' "$CLAUDE_DIR/agents/gk-planner.md"
./install.sh --update >/dev/null 2>&1
grep '^model:' "$CLAUDE_DIR/agents/gk-planner.md"
```
Expected: `model: opus` — the edit survived `--update`. This is the whole point
of `install_file_once`; if it prints `model: fable`, a user's model binding is
being silently reverted on every update.

Then confirm a normal shipped file *is* still refreshed, so `install_file_once`
did not accidentally freeze everything:
```bash
sed -i.bak '1s/^/# local edit\n/' "$CLAUDE_DIR/playbooks/the-loop.md"
./install.sh --update >/dev/null 2>&1
head -1 "$CLAUDE_DIR/playbooks/the-loop.md"
```
Expected: the `# local edit` line is gone — `--update` still refreshes
manifest-tracked files it did not mark install-once. (An unmodified file is
refreshed; this one was modified, so if it is preserved instead, that is the
normal locally-modified path and the probe should be re-run after restoring the
file to its shipped state.)

Clean up:
```bash
rm -rf "$CLAUDE_DIR" "$CODEX_DIR"; unset CLAUDE_DIR CODEX_DIR
```

- [ ] **Step 8: Commit**

```bash
git add install.sh install-codex.sh
git commit -m "feat(install): install role files (install-once) and register routing hooks

Role files carry the user's model bindings, so --update must not overwrite
them. The Codex ledger registers with matcher '*' — a Codex tool-event hook
without a matcher silently never fires."
```

---

### Task 7: Doctor probes

**Files:**
- Modify: `claude-config/skills/groundskeeper-doctor/SKILL.md`

**Interfaces:**
- Consumes: role file locations, ledger schema, hook paths, and the skill's `seat:` key from all prior tasks.

- [ ] **Step 1: Write the probe and watch it fail**

Run:
```bash
grep -c "role-routing\|gk-planner" claude-config/skills/groundskeeper-doctor/SKILL.md
```
Expected: `0`

- [ ] **Step 2: Add probe 6 to the doctor skill**

Append after the existing probe 5 block:

```markdown
6. **Role routing is wired, and the hooks actually fire.** Registration is not
   evidence: Codex accepts unknown event names in `hooks.json` without error and
   never fires them, and a Codex tool-event hook registered without a `matcher`
   also never fires. Both failures look identical to a working install at the
   file level, so probe firing.

   First, report the bound model for every role — a typo'd model id falls back
   silently rather than erroring:
   ```bash
   for f in ~/.claude/agents/gk-*.md; do
     [ -e "$f" ] || continue
     printf '%s: %s\n' "$(basename "$f" .md)" "$(grep -m1 '^model:' "$f" | cut -d' ' -f2-)"
   done
   for f in ~/.codex/agents/gk-*.toml; do
     [ -e "$f" ] || continue
     printf '%s: %s\n' "$(basename "$f" .toml)" "$(grep -m1 '^model' "$f" | cut -d'"' -f2)"
   done
   ```
   Every `gk-planner`/`gk-reviewer`/`gk-executor` present in an installed
   harness must print a model. A missing line means the role is not installed.

   Cross-check the Codex ids against what Codex will actually accept — this is
   the probe that catches a model that shipped under a new name:
   ```bash
   python3 -c "
   import json,glob,re,sys
   ids=set(re.findall(r'\"(?:id|slug)\":\s*\"([^\"]+)\"',open('$HOME/.codex/models_cache.json').read()))
   bad=0
   for f in glob.glob('$HOME/.codex/agents/gk-*.toml'):
       m=re.search(r'^model\s*=\s*\"([^\"]+)\"',open(f).read(),re.M)
       if m and m.group(1) not in ids:
           print('UNKNOWN MODEL:',f,m.group(1)); bad=1
   print('all role models known to Codex' if not bad else '')
   "
   ```

   Then probe both hooks with synthetic payloads. Expect `ledger exit=0` (it
   observes, never blocks) and `nudge exit=2` (it fires):
   ```bash
   D=$(mktemp -d); export GK_ROLE_LEDGER="$D/role-routing.jsonl"
   echo '{"session_id":"probe","tool_name":"Write","tool_input":{"file_path":"/tmp/x.py"}}' \
     | ~/.claude/hooks/role-routing-ledger.sh; echo "ledger exit=$?"
   grep -c '"kind": "edit"' "$GK_ROLE_LEDGER"   # expect 1
   echo '{"session_id":"probe","stop_hook_active":false}' \
     | ~/.claude/hooks/role-routing-nudge.sh; echo "nudge exit=$?"
   unset GK_ROLE_LEDGER; rm -rf "$D"
   ```

   Confirm the ledger is accumulating in real use — `tail -1
   ~/.claude/role-routing.jsonl` should be recent. A ledger that stopped growing
   means the hook silently died, and fail-open cuts both ways.

   Finally, report the declared seat, because routing is wrong in a way nothing
   else will surface if this disagrees with the model actually in the chair:
   ```bash
   grep -m1 '^seat:' ~/.claude/skills/two-model-loop/SKILL.md
   ```
```

- [ ] **Step 3: Run the probes and verify they pass**

Run every command block added in Step 2, in order.
Expected: a model line per installed role, `all role models known to Codex`, `ledger exit=0`, `1`, `nudge exit=2`, and a `seat:` line.

- [ ] **Step 4: Commit**

```bash
git add claude-config/skills/groundskeeper-doctor/SKILL.md
git commit -m "feat(doctor): probe role bindings and routing-hook firing

Reports the bound model per role and cross-checks Codex ids against
models_cache.json, because a typo'd model id falls back silently. Probes
firing rather than registration: Codex accepts unknown event names and
matcher-less tool hooks without error, and neither ever fires."
```

---

### Task 8: Playbook rule and index

**Files:**
- Modify: `claude-config/playbooks/models-and-harnesses.md`
- Modify: `claude-config/playbooks/INDEX.md`

- [ ] **Step 1: Check the current state**

Run:
```bash
grep -n "two-model-loop" claude-config/playbooks/*.md || echo "FAIL: no playbook mentions the skill"
```
Expected: `FAIL: no playbook mentions the skill`

- [ ] **Step 2: Add the rule to `models-and-harnesses.md`**

Insert after the "Pick the model tier by the shape of the work" rule:

```markdown
### Bind the tiers to named roles, not to your memory
**Why:** "Pick the tier by the shape of the work" is a rule someone has to
remember at the moment of dispatch, which is exactly when attention is on the
work instead. Bound roles make the split structural: `gk-planner` and
`gk-reviewer` on the planner tier and read-only by construction, `gk-executor`
on the executor tier. A reviewer that cannot edit cannot quietly repair what it
found and report success.
**How to apply:** Use the `two-model-loop` skill. Re-point a role at a new model
by editing one line in that harness's role file — `~/.claude/agents/gk-*.md` or
`~/.codex/agents/gk-*.toml`. Keep each harness's copy self-contained: either
tool must install on a machine where the other is absent. Probe the bindings
with `groundskeeper-doctor` rather than trusting them; a typo'd model id falls
back silently rather than erroring.
```

Add to that file's "See also":

```markdown
- `two-model-loop` skill — the executable form of the two rules above
```

- [ ] **Step 3: Add a row to the `INDEX.md` task map**

`INDEX.md`'s table maps tasks to *playbooks*, not skills, so the row points at
the playbooks and the skill is reached through `models-and-harnesses.md`. Insert
directly after the `Downgrading model tier…` row in the "When multiple playbooks
apply" table:

```markdown
| Splitting work across two model tiers (planner/executor) | `models-and-harnesses.md`, `model-calibration.md` |
```

- [ ] **Step 4: Verify**

Run:
```bash
grep -n "two-model-loop" claude-config/playbooks/models-and-harnesses.md claude-config/playbooks/INDEX.md
grep -ho 'playbooks/[a-z-]*\.md' claude-config/skills/*/SKILL.md | sort -u | \
  while read -r p; do test -f "claude-config/$p" || echo "MISSING: $p"; done
```
Expected: matches in both files; no `MISSING:` lines.

- [ ] **Step 5: Commit**

```bash
git add claude-config/playbooks/
git commit -m "docs(playbooks): bind tiers to named roles

Records why the tier split moved from a remembered rule to bound role files,
and where to re-point a role when a model ships."
```

---

## Descoped

Deliberately not in this plan:

- **`verification-nudge.sh` on Codex.** `install-codex.sh:52-55` claims Codex has no `Stop` event; that is false as of 0.146.0, so the hook has a home there. Real, but a separate change with its own probe.
- **`multi_agent_v2`.** Stable but off by default. Its effect on role files is unknown; re-probe when enabling it.
- **Auto-detecting the seat.** The skill declares it; nothing verifies the declaration matches the model actually in the chair. Probe 6 reports both so a human can compare. Automating the comparison is a follow-up.
- **Review quality.** The nudge can tell whether a review happened, never whether it was any good. That remains a human judgment.
