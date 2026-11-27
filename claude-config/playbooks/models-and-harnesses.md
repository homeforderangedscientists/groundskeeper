# The Model and the Harness

> What changes when the model or the harness changes — and what never does. These playbooks grew up inside Claude Code, but the practice is portable to any model and any harness. This file is the translation layer.

## The layer mapping

Agent harnesses have converged on the same surfaces. File knowledge by *layer*, not by filename.

*This table is a snapshot, last checked 2026-11-26. The Claude Code column was checked against a running install. The Codex column was not — Codex was not installed on the machine that wrote it — and comes from this repo's own Codex installer plus vendor and third-party write-ups. Every cell is a claim about software that ships weekly: probe the cell you are about to rely on (the harness's own `--help`, its changelog, a one-line test) before you build on it.*

| Layer | Claude Code | Codex CLI | Others |
|---|---|---|---|
| **Instructions file** | `CLAUDE.md` (import or mirror `AGENTS.md` into it) | `AGENTS.md` | `AGENTS.md` is the cross-tool standard, stewarded by the Agentic AI Foundation since 2025-12; Cursor reads it plus `.cursor/rules/*.mdc` (`.cursorrules` is legacy); Gemini CLI reads `GEMINI.md` |
| **Memory** | Native, file-based, typed (`user` / `feedback` / `project` / `reference`) with a `MEMORY.md` index | Native memories (reported in its changelog; unprobed here) | Varies — where absent, put durable facts in the repo |
| **Procedures** | Skills (`SKILL.md`) | Skills, same `SKILL.md` format | Agent Skills is an open format; most harnesses read it |
| **Roles / subagents** | `agents/*.md` with `model`, `effort`, tool restrictions | `agents/*.toml` with `model`, `model_reasoning_effort`, `sandbox_mode` | Varies |
| **Hooks** | `settings.json` or a plugin's `hooks/hooks.json` | `hooks.json`; inert until trusted in-session | Sometimes absent — fall back to git hooks and CI |
| **Permissions** | `settings.json` rules plus a permission mode (ask, auto-accept, classifier-reviewed auto, plan) | Sandbox mode plus approval policy | Per-harness |
| **Packaging** | Plugins from a marketplace: skills, agents, and hooks, versioned, with install / update / uninstall | Agent plugin manifests (reported from 0.146; unprobed here) | Copy-install scripts |
| **Unattended work** | Background agents, scheduled cloud tasks, saved workflow scripts | Cloud tasks, `codex exec` | CI cron |

Prefer the portable homes: project facts in `AGENTS.md`, procedures in versioned skill files the repo carries, scar tissue in `docs/` and retros. Reserve harness-native layers for what genuinely needs them (hooks, permissions, per-user memory). *The repo is the only harness everything can read.*

## Rules

### Evidence rules are model-invariant. Pacing rules are calibration, and calibration moves both ways
**Why:** These playbooks hold two kinds of rule. Evidence rules target structural properties of the partnership — cold starts, prose-vs-evidence, irreversibility — and no model outgrows them: a better model fails less often and *more convincingly*. Pacing rules — step size, mandatory brainstorms, plan-before-first-edit, fan-out caps — compensate for a capability gap, and a rule that compensates for a gap that has closed is pure cost. An earlier edition of this file said to never relax anything; the result was a ratchet, and a 1,262-line plan for a six-file change.
**How to apply:** On a model switch in either direction, work `model-calibration.md`. What never relaxes: evidence before assertions, the revert question, probes on beliefs, blast-radius confirmation, secrets hygiene, retros, human ownership of taste. What gets re-measured every generation: everything about how finely work is pre-chewed. Relax a pacing rule on a measurement (the rule's own revert question), never on a mood — and tighten it again the same way.

### Pick the model tier by the shape of the work, not the size of the diff
**Why:** Mechanical fan-out behind good gates tolerates a cheap tier; taste, voice, and synthesis reward the top tier even for a twenty-line diff. No gate can catch a persona drifting toward generic — the quality has to be in the generation, not the filter.
**How to apply:** Orchestration bookkeeping, mechanical refactors, scaffolds against a tight interface → cheaper tier plus gates. Voice work, judgment-heavy synthesis, N-similar-outputs-that-must-not-blur → top tier. Reasoning effort is a second dial on the same choice: high for planning and review, lower for execution against a plan. Case-study precedent: a mid-tier dispatcher coordinating top-tier per-persona writing dispatches — *"the model needed to hold five distinct voices in mind and not bleed them into each other."*

### Bind the tiers to named roles, not to your memory
**Why:** "Pick the tier by the shape of the work" is a rule someone has to remember at the moment of dispatch, which is exactly when attention is on the work instead. Bound roles make the split structural: `gk-planner` and `gk-reviewer` on the planner tier and read-only by construction, `gk-executor` on the executor tier. A reviewer that cannot edit cannot quietly repair what it found and report success.
**How to apply:** Use the `two-model-loop` skill. Re-point a role at a new model by editing one line in that harness's role file — `~/.claude/agents/gk-*.md` or `~/.codex/agents/gk-*.toml`. Keep each harness's copy self-contained: either tool must install on a machine where the other is absent. Probe the bindings with `groundskeeper-doctor` rather than trusting them. Two silent failures to probe for: a typo'd model id falls back rather than erroring, and a *valid* id can be the wrong tier — vendors reuse tier names across generations with a different rank, so a version bump in place can demote a role without any error at all.

### A review is worth its independence, not its tier
**Why:** A reviewer running the same model as the author, fed the author's summary, shares the author's blind spots and inherits its framing. Three things make a review independent, in rising order of strength: no write access (it cannot repair and report success), a fresh context (it has not read the author's reasoning), and a different model family (its blind spots are uncorrelated).
**How to apply:** `gk-reviewer` supplies the first two by construction. Where two vendors' harnesses are installed, route the review of one vendor's diff to the other's top tier — that is the third. Do not stack reviews that share all three properties and call it rigor; two same-model passes over the same summary are one review, twice.

### Trust harness claims the way you trust "tests pass": with evidence
**Why:** The harness is software. Edit tools have reported success without persisting (shipped: route components nothing routed to). CLIs have returned a 20-char slice of a 64-char secret, exit code zero. Sandboxes can't always kill what they spawn. CI providers have billing disputes on your ship day.
**How to apply:** For harness operations whose silent failure is expensive, verify with an independent read: `git diff` after the edit, a length check on the sourced secret, the API call that shows the protection object. Keep a rehearsed manual fallback for every automated rail (see `workspace.md`) and a tracker-independent place to persist a found bug.

## Pins

- *Evidence never relaxes. Pacing is re-measured every generation, in both directions.*
- *Gates can judge mechanics, so mechanics can go cheap. Nothing but the model judges voice, so voice goes expensive.*
- *A tier name is not a rank. Read the catalog; never bump the number.*
- *Independence is no write access, a fresh context, and a different model. Count how many your review has.*
- *File knowledge by layer, not by filename. The repo is the only harness everything can read.*
- *The harness is part of the environment that matters. Verify it like one.*

## See also

- `model-calibration.md` — the dials, the downgrade move, and the upgrade checklist
- `workspace.md` — what belongs in each layer
- `verification.md` — the evidence discipline this extends one layer down
- `parallel-agents.md` — model-tier choices for dispatched work
- `two-model-loop` skill — the executable form of the role-binding and review rules
