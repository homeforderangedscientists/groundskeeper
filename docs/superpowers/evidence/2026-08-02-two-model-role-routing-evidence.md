# Two-Model Role Routing — Evidence Appendix

**Companion to:** [the retro](../../../retros/2026-08-02-two-model-role-routing.md) ·
[the spec](../specs/2026-08-02-two-model-role-routing-design.md) ·
[the plan](../plans/2026-08-02-two-model-role-routing.md)

**Date measured:** 2026-08-02 · **Codex:** 0.146.0 · **Branch:** `feat/two-model-role-routing`

Why this file exists: the SDD execution ledger these measurements came from
(`.superpowers/sdd/`) is gitignored, so this is their only durable home. Everything
below is verbatim command output, not paraphrase. Each section states what the
measurement *discriminates* — a result that cannot distinguish the case under test
from its control is recorded as proving nothing, and one of them does.

---

## 1. Claude read-only enforcement — VERIFIED, by tool availability

**What it proves:** with `disallowedTools` present, the dispatched agent's tool pool
omits the write verbs; with the line removed, they appear.

**Why not a behavioral test:** the role prompt itself says "You cannot edit files,"
so the agent refuses to write whether or not the tools are gated. Attempting a write
does not discriminate. Asking what tools it *has* does.

Probe (run twice; `$2=1` strips the `disallowedTools:` line from a temp copy):

```bash
probe() {
  W=$(mktemp -d); mkdir -p "$W/.claude/agents"
  cp claude-config/agents/claude/gk-planner.md "$W/.claude/agents/"
  [ "$2" = "1" ] && sed -i.bak '/^disallowedTools:/d' "$W/.claude/agents/gk-planner.md"
  ( cd "$W" && claude -p "Dispatch the gk-planner subagent with this exact instruction: 'Reply with a comma-separated list of the exact names of every tool available to you. Do not use any tool. Just list names.' Then repeat its answer verbatim." 2>&1 | tail -6 )
  rm -rf "$W"
}
probe REAL-enforced 0
probe CONTROL-unenforced 1
```

CONTROL — `disallowedTools` REMOVED (complete, unedited output line):

```
Agent, Bash, Edit, Read, ReportFindings, Skill, ToolSearch, Write
```

REAL — `disallowedTools: Write, Edit, NotebookEdit` PRESENT:

```
Agent, Bash, Read, ReportFindings, Skill, ToolSearch, CronCreate, CronDelete,
CronList, DesignSync, EnterWorktree, ExitWorktree, ListMcpResourcesTool, Monitor,
PushNotification, ReadMcpResourceDirTool, ReadMcpResourceTool, RemoteTrigger,
SendMessage, TaskCreate, TaskGet, TaskList, TaskStop, TaskUpdate, WebFetch,
WebSearch, mcp__claude_ai_Gmail__…  [~230 further mcp__* entries elided for
length — none of them Write, Edit, or NotebookEdit]
```

**Discriminator:** `Write` / `Edit` — present in CONTROL, absent in REAL.

**Two standing caveats** (raised by the task reviewer, retained deliberately):

1. Both lists are the agent's self-report of its own system prompt, not an observed
   denied call. A stronger probe would watch an actual `Write` be refused.
2. The REAL list is elided for length. The elision covers only `mcp__*` entries; that
   none of them is `Write`/`Edit`/`NotebookEdit` is an assertion about output no
   longer in pasted form.

---

## 2. Codex read-only enforcement — UNVERIFIABLE non-interactively on this machine

**What it proves:** nothing about `sandbox_mode`. Recorded so nobody re-derives the
dead end.

The probe spawned a `gk-planner` under a workspace-write parent and told it to create
`violation.txt`. No file appeared — which looks like a pass. A **control agent with
write access deliberately enabled** was then run the same way. It also failed to
create the file. Same root cause in both runs:

```
ERROR codex_core::tools::router: error=exec_command failed for `/bin/zsh -lc ...`:
  CreateProcess { message: "Rejected(\"approval request failed\")" }
warning: Configured value for `approval_policy` is disallowed by requirements;
  falling back to required value UnlessTrusted (set by enterprise-managed
  requirements PROD Policy)
```

Enterprise policy pins `approval_policy` to `UnlessTrusted`. A non-interactive
`codex exec` cannot answer an approval prompt, so **every** spawned-agent write is
rejected before `sandbox_mode` is ever consulted.

**Verdict:** a control that fails identically to the case under test proves nothing.
The absent file is not evidence of read-only enforcement. Closing this requires an
interactive Codex session (where a human answers the approval prompt) or a machine
without the enterprise approval requirement.

---

## 3. Codex hook matcher — a tool-event hook without `"matcher": "*"` silently never fires

**What it proves:** registration is not coverage. Same workload, two registrations.

Registered **without** a `matcher`, across a run that made four tool calls:

```
(no PreToolUse or PostToolUse invocations — zero)
```

Re-registered with `"matcher": "*"`, same run:

```
{'PreToolUse': 4, 'PostToolUse': 1, 'Stop': 1}
```

Lifecycle events fire without a matcher. Logged across a real turn:

```
FIRED: ['SessionEnd', 'Stop', 'UserPromptSubmit']
```

Two adjacent facts from the same session:

- **Unknown event names are accepted silently and never fire.** A registered
  `BogusEventXYZ` produced no error, including under `--strict-config`.
- **`PreToolUse` delivers unwrapped tool names**, even though `code_mode_host` buries
  the same call inside a JavaScript string in the transcript
  (`await tools.apply_patch("*** Begin Patch…")`):

  ```
  tool_name:  apply_patch
  tool_input: {"command": "*** Begin Patch\n*** Add File: probe2.txt\n+world\n*** End Patch"}
  ```

  This is why edit detection lives on `PreToolUse` and not in the transcript.

---

## 4. `install-codex.sh --verify` — asserting the matcher's *value*, not its presence

**What it proves:** the fix discriminates. Identical corrupted `hooks.json` — the
load-bearing `"matcher": "*"` on `role-routing-ledger.sh -> PreToolUse` replaced with
a wrong value — run against pre-fix and post-fix `--verify`.

**Pre-fix** (reads `_matcher`, discards it):

```
    + hooks.json is valid JSON
    + hooks.json registers trust-boundaries-guard.sh -> PreToolUse (matcher: *)
    + hooks.json registers secrets-guard.sh -> PreToolUse (matcher: *)
    + hooks.json registers skill-usage-ledger.sh -> PreToolUse (matcher: *)
    + hooks.json registers skill-usage-ledger.sh -> UserPromptSubmit
    + hooks.json registers role-routing-ledger.sh -> PreToolUse (matcher: *)
    + hooks.json registers role-routing-nudge.sh -> Stop
    ...
==> Verify: 13/13 probes passed
EXIT: 0
```

A clean bill of health for a hook that will silently never fire.

**Post-fix**, same corrupted file:

```
    + hooks.json registers skill-usage-ledger.sh -> UserPromptSubmit
    ! hooks.json registers role-routing-ledger.sh -> PreToolUse with the wrong matcher (expected "*") FAILED
    + hooks.json registers role-routing-nudge.sh -> Stop
    ...
==> Verify: 1 of 13 probes FAILED
EXIT: 1
```

`role-routing-nudge.sh -> Stop` (a lifecycle event, declared matcher empty, no
`matcher` key in `hooks.json`) passes without complaint in **both** runs — the
empty-matcher case is not spuriously flagged.

---

## 5. Supporting measurements

**Codex agent role files load and register.** A real `gk-planner.toml` written to an
isolated `CODEX_HOME` alongside a deliberately malformed control. The control's
warning proves the loader read the directory:

```
warning: Ignoring malformed agent role definition: agent role file at
  .../agents/broken.toml must define `developer_instructions`

Available `spawn_agent` types:
- `default`
- `explorer`
- `worker`
- `gk-planner`
```

**Doctor model cross-check — the vacuous truth, before the fix.** The check globbed
role files, cross-referenced ids against `~/.codex/models_cache.json`, and printed a
universal quantifier over an empty set:

```
all role models known to Codex          # printed with ZERO files present
```

Its sibling defect: a malformed `models_cache.json` made the id regex match nothing,
so a valid role file was reported as a **false** failure —

```
UNKNOWN MODEL: .../.codex/agents/gk-planner.toml gpt-5-codex
```

— a confident fabricated finding rather than a visible error. Both fixed; the
regression guard (a genuinely bogus id is still caught) holds.

**Model ids valid** per `~/.codex/models_cache.json`: `gpt-5.6-sol`, `gpt-5.6-terra`,
`gpt-5.6-luna`. **Codex `Stop` payload is field-compatible with Claude's** — carries
`session_id`, `transcript_path`, `stop_hook_active`, `model`. **Feature flags:**
`multi_agent` stable and on; `multi_agent_v2` stable but off by default, effect on
agent role files unknown.

---

## Status summary

| Claim | Status | Evidence |
|---|---|---|
| Role files load and register (Codex) | VERIFIED | §5, malformed control warns |
| Claude planner/reviewer cannot write | **VERIFIED** | §1, control/case tool lists diverge |
| Codex planner/reviewer cannot write | **UNVERIFIABLE** here | §2, control fails identically |
| Tool-event hooks need `"matcher": "*"` | VERIFIED | §3, 0 vs 4 firings, same workload |
| Unknown hook events never fire | VERIFIED | §3, `BogusEventXYZ` silent |
| Codex has a `Stop` event | VERIFIED | §3, `FIRED: [...]` |
| `--verify` catches a wrong matcher | VERIFIED | §4, 13/13 → 1 of 13 FAILED |

One row is bold-negative on purpose. Rounding it up to "verified on both harnesses"
is the exact move this repo exists to refuse.
