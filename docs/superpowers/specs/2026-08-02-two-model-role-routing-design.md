# Two-Model Role Routing — Design

> Codify a planner/reviewer model and an executor model as named, configurable
> roles that dispatch automatically in both Claude Code and Codex.

**Status:** implemented (branch `feat/two-model-role-routing`)
**Date:** 2026-08-02
**Ships in:** groundskeeper (`claude-config/`, `install.sh`, `install-codex.sh`)

## Problem

Model tiers differ in what they are good at. `models-and-harnesses.md` already
says to pick the tier by the shape of the work — synthesis and judgment to the
strong model, mechanics to the cheap one — but says it as a rule a human is
expected to remember and apply by hand. Nothing executes it.

The goal is to make the split structural: a planner/reviewer model and an
executor model, bound to named roles, dispatched without the human switching
sessions, and re-pointed at a new model by editing one line when one ships.

Concretely: Fable plans and reviews, Opus executes. Or in Codex, Sol plans and
reviews, Terra executes.

## Decisions

Four decisions were made during design, each with its reasoning, because the
reasoning is what tells a future reader which decisions are safe to revisit.

### 1. Auto-dispatch, not a file handoff

The handoff happens through subagent dispatch inside one session, not through a
plan document the human carries between two sessions. Both harnesses support
this natively (verified below), so the cost is accepting that the two harnesses'
configurations diverge — which they do, and which is fine.

### 2. Per-tool configuration, fully duplicated

No shared roles file, no generator. Each harness gets its own self-contained
role files carrying both the role prompt and the model binding.

**Why:** Codex may be installed on a machine where Claude Code is not. A shared
config layer would make the Codex install depend on a Claude-shaped path for no
benefit. The cost — role prompts drifting apart between harnesses over time — is
accepted and should be checked at audit time.

**Standing principle, worth carrying beyond this design:** either harness must
be independently installable. Nothing in one tool's configuration may be
load-bearing for the other.

### 3. The executor holds the main session

The main loop runs the executor tier and dispatches *up* to the planner and
reviewer, rather than the planner driving and dispatching down.

**Why:** Codex is currently configured to always launch on `gpt-5.6-terra`, and
that default is outside the user's control. This is a constraint, not a
preference — `model-calibration.md` warns that the weaker model is the worse
orchestrator, and having it decide when to escalate is the wrong direction.

Two consequences follow, and both are requirements rather than nice-to-haves:

- The seat must be flippable in one line, because it is expected to flip.
- Escalation must not depend on the executor-tier main loop *remembering* to
  escalate. That rigor is relocated into layers that do not degrade (§Escalation).

### 4. Three roles, all with pinned models

`gk-planner`, `gk-reviewer`, `gk-executor`. The first two are read-only; the
third is the fan-out worker and is unused until the main loop fans out or the
seat flips.

`gk-executor` pins its model explicitly rather than inheriting. Codex's
`spawn_agent` tool documents that "spawned agents inherit your current model by
default" — so on a seat flip, unpinned fan-out agents would silently run at
planner-tier cost with no error surfaced. Pinning costs one line and removes a
failure mode whose entire character is that it is silent.

## Architecture

Three roles × two harnesses = six files, each self-contained.

| | Claude Code | Codex |
|---|---|---|
| Location | `~/.claude/agents/<name>.md` | `~/.codex/agents/<name>.toml` |
| Format | YAML frontmatter + markdown body | TOML |
| Role prompt | markdown body | `developer_instructions` |
| Model binding | `model:` | `model` |
| Read-only enforcement | `disallowedTools:` denylist | `sandbox_mode = "read-only"` |
| Reasoning effort | `effort:` | `model_reasoning_effort` |
| Dispatch | `Agent` tool | `spawn_agent` tool |
| Project override | `.claude/agents/` | `.codex/agents/` |

### Role definitions

| Role | Tier | Write access | Dispatched when |
|---|---|---|---|
| `gk-planner` | planner (Fable / Sol) | none | before the first edit of a task |
| `gk-reviewer` | planner (Fable / Sol) | none | after implementation, before "done" |
| `gk-executor` | executor (Opus / Terra) | workspace-write | fan-out, or after a seat flip |

**Planner and reviewer are read-only by construction.** This is the load-bearing
property of the design: "the planner plans and the executor executes" becomes
structurally true rather than an instruction a model can drift away from. It
also keeps the reviewer's verdict independent — a reviewer that cannot edit
cannot quietly repair what it found and then report success.

### File shapes

`~/.codex/agents/gk-planner.toml`:

```toml
name = "gk-planner"
description = "Authors an implementation plan before any code is written. Read-only."
model = "gpt-5.6-sol"
model_reasoning_effort = "high"
sandbox_mode = "read-only"
developer_instructions = """
<role prompt: explore before planning, 2-5 minute steps, plan-quality-rubric>
"""
```

`~/.claude/agents/gk-planner.md`:

```yaml
---
name: gk-planner
description: Authors an implementation plan before any code is written. Read-only.
model: fable
effort: high
disallowedTools: Write, Edit, NotebookEdit
---

<same role prompt>
```

Read-only is enforced with `disallowedTools` rather than a `tools` allowlist.
Two documented behaviours make the allowlist the wrong tool: a `tools` list that
resolves to nothing causes the subagent to fail to launch, and background
subagents have their built-in tool set filtered independently, so the same
allowlist resolves differently in the foreground and the background. A denylist
inherits the normal pool and subtracts exactly the write verbs, which is the
property actually wanted.

The other two roles follow the same shape with different prompts, models, and —
for `gk-executor` — write access.

### What each role prompt must contain

The prompt body is written once per role and duplicated verbatim into both
harnesses (Decision 2). Each must cover:

- **`gk-planner`** — explore the codebase before planning, never from the ticket
  alone; 2–5 minute steps as a hard ceiling; state expected test output per
  step; end with a descope list. Must satisfy `plan-quality-rubric`. Must state
  that it cannot edit files and must not pretend otherwise.
- **`gk-reviewer`** — review the diff against the plan, not against its own
  taste; require pasted command output as evidence and treat prose summaries as
  unverified; ask the revert question ("would these tests pass if the change
  were reverted?"); return a verdict plus specific findings, never a repair.
  Must state that it cannot edit files.
- **`gk-executor`** — TDD per `superpowers:test-driven-development`; own only
  the files assigned to it, per `parallel-agents-topology`; report evidence, not
  claims; stop and report rather than widening scope when the plan is wrong.

## Escalation

Because the main loop is the weaker orchestrator (Decision 3), escalation is
carried by three layers rather than by the model's judgment.

1. **Skill — `two-model-loop`.** The portable prompt layer. Self-triggers on
   implementation work and carries a hard checklist: before the first edit,
   dispatch `gk-planner`; after implementation, dispatch `gk-reviewer`; the
   reviewer's verdict is the evidence, not the executor's own summary.

2. **Hooks — a ledger on `PreToolUse`, a nudge on `Stop`.** The layer that does
   not degrade. Two scripts rather than one, because transcript parsing is not
   portable (see below):

   - `role-routing-ledger.sh` on `PreToolUse` (matcher `*`) records two facts
     per session to `role-routing.jsonl`: a file was edited, and `gk-reviewer`
     was dispatched. Detection is by **payload shape**, never by tool name —
     the rule commit `117d744` already established for the other guards.
   - `role-routing-nudge.sh` on `Stop` reads that ledger for the current
     `session_id`. Edits recorded, no reviewer recorded → nudge. Non-blocking,
     matching `verification-nudge.sh` precedent.

   This mirrors the existing `skill-usage-ledger.sh` pattern and sidesteps
   transcript parsing entirely, which matters because the two harnesses'
   transcript schemas share nothing: Claude writes
   `{"type":"assistant","message":{"content":[…]}}`, Codex writes
   `{"type":"response_item","payload":{…}}`. Worse, Codex runs `code_mode_host`
   by default, so in the *transcript* a file edit appears as a `custom_tool_call`
   named `exec` whose real operation is buried in a JavaScript string
   (`await tools.apply_patch("*** Begin Patch…")`). Any transcript-driven edit
   detection would have to parse that. The `PreToolUse` payload does not have
   this problem — it delivers the unwrapped, semantic tool name.

3. **The seat, as one documented line.** The skill declares the seat in its
   frontmatter — `seat: executor` or `seat: planner` — and branches its
   checklist on that value. In the executor seat it dispatches `gk-planner` up
   before editing; in the planner seat it dispatches `gk-executor` down to
   implement. Flipping the seat edits that one line and nothing else; the role
   files are identical in both seats.

Enforcement is deliberately a nudge rather than a blocking `PreToolUse` guard on
the first edit. Blocking was considered and rejected as too aggressive for a
discipline that has legitimate exceptions.

## Configurability

**Re-pointing a role at a new model is one line, in the tool you use.**
`model: fable` becomes `model: <next>`; `model = "gpt-5.6-sol"` becomes the new
id. No generator, no shared file, no cross-tool coupling.

**Installers treat role files as install-once.** They carry user configuration,
so `--update` must never overwrite them. They remain manifest-tracked so
`--force` can refresh them deliberately. **Correction:** `install.sh` has no
`--verify` flag at all — it exits 2 on any unrecognized flag — and
`install-codex.sh --verify` (which does exist) has no role-file probe; its
`--verify` covers playbooks, skill pointers, AGENTS.md, and hook
registration/matcher-value, not role-file drift. Role-file drift is currently
reported by `groundskeeper-doctor` probe 7 (bound model per role), not by
either installer's `--verify`.

**`groundskeeper-doctor` gains two probes:**

- *Report the bound model per role*, and cross-check Codex model ids against
  `~/.codex/models_cache.json`. A typo'd model id otherwise falls back silently.
- *Verify the `Stop` hook fires*, not merely that it is registered. Codex
  accepts unknown event names in `hooks.json` without error and never fires
  them (verified below), so registration is not evidence of coverage. This is
  the same "believe you are covered" failure `install-codex.sh` already warns
  about for hook trust.

## Verified facts

All of the following were confirmed empirically against **Codex 0.146.0** on
2026-08-02, not read from documentation.

**Agent role files load and register.** A real `gk-planner.toml` was written to
an isolated `CODEX_HOME`, alongside a deliberately malformed control file. The
control produced a loud warning — proving the loader read the directory — and
`gk-planner` appeared in the agent list:

```
warning: Ignoring malformed agent role definition: agent role file at
  .../agents/broken.toml must define `developer_instructions`

Available `spawn_agent` types:
- `default`
- `explorer`
- `worker`
- `gk-planner`
```

**Hook events that actually fire.** Every hook payload was logged to disk across
a real turn:

```
FIRED: ['SessionEnd', 'Stop', 'UserPromptSubmit']
```

**Unknown hook events are silently ignored.** A registered `BogusEventXYZ` never
fired and produced no error, including under `--strict-config`. This is the
basis for the doctor probe above.

**A `matcher` is required on tool events, or the hook silently never fires.**
`PreToolUse` and `PostToolUse` registered *without* a `matcher` did not fire once
across a run that made four tool calls. Re-registered with `"matcher": "*"`, the
same run produced `{'PreToolUse': 4, 'PostToolUse': 1, 'Stop': 1}`. Lifecycle
events (`Stop`, `UserPromptSubmit`, `SessionEnd`) fire without a matcher. The
existing `hooks.json` already gets this right; the new registration must too,
and the doctor probe must confirm firing rather than registration.

**`PreToolUse` delivers unwrapped tool names**, despite `code_mode_host` wrapping
the same call in the transcript:

```
tool_name:  apply_patch
tool_input: {"command": "*** Begin Patch\n*** Add File: probe2.txt\n+world\n*** End Patch"}
```

This is why detection lives on `PreToolUse` and not in the transcript.

**Codex `Stop` payload is field-compatible with Claude's** — it carries
`session_id`, `transcript_path`, `stop_hook_active`, and `model`.

**Model ids valid** per `~/.codex/models_cache.json`: `gpt-5.6-sol`,
`gpt-5.6-terra`, `gpt-5.6-luna`.

**Feature flags:** `multi_agent` is stable and on. `multi_agent_v2` is stable
but off by default.

**Claude Code frontmatter** (from the subagent reference): `model` accepts
`sonnet`, `opus`, `haiku`, `fable`, a full model ID, or `inherit`, defaulting to
`inherit`. `fable` is valid, closing the last open question from design. The
`disallowedTools` and `effort` fields are documented and used above.

## Out of scope

Two findings surfaced during design that are real but belong to separate
changes:

- `install-codex.sh:52-55` states that Codex has no `Stop` event and therefore
  does not install `verification-nudge.sh` there. That is now false —
  `verification-nudge.sh` has a home on Codex.
- `multi_agent_v2` is stable but off. Its effect on agent role files is unknown
  and should be re-probed if it is enabled.

## Success criteria

- Six role files install; all six load without warnings in their harness.
- `gk-planner` and `gk-reviewer` cannot write files, verified by attempting
  one. **Codex caveat:** on Claude Code this is verified by *tool
  availability*, not by attempting a write — with `disallowedTools` set, the
  dispatched agent's own tool list omits `Write`/`Edit`/`NotebookEdit`;
  without it, those tools appear. Attempting a write does not discriminate,
  because the role prompt tells the agent it cannot edit files and it refuses
  either way, enforced or not. On Codex this is **UNVERIFIABLE
  non-interactively** wherever an enterprise `approval_policy` requirement is
  pinned: a spawned agent's write is rejected with `Rejected("approval
  request failed")` before `sandbox_mode` is ever consulted, and a
  deliberately-writable control agent fails identically — a control that
  fails the same way as the case under test proves nothing. An interactive
  Codex session, where a human can answer the approval prompt, would verify
  it.
- A task run in the executor seat dispatches the planner before the first edit
  and the reviewer before completion, without the human asking.
- Changing one `model` line re-points a role, confirmed by a doctor probe
  reporting the new binding.
- `groundskeeper-doctor` reports bound models and proves the `Stop` hook fires.
- `--update` leaves an edited role file untouched.
