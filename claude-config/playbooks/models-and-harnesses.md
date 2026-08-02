# The Model and the Harness

> What changes when the model or the harness changes — and what never does. These playbooks grew up inside Claude Code, but the practice is portable to any model (Claude, GPT, GLM, Qwen, whatever ships next) and any harness (Claude Code, Codex, opencode, Cursor, Gemini CLI). This file is the translation layer.

## The layer mapping

Every agent harness converges on the same five surfaces. File knowledge by *layer*, not by filename:

| Layer | Claude Code | Cross-tool / others |
|---|---|---|
| **Instructions file** | `CLAUDE.md` | `AGENTS.md` (emerging standard: Codex, opencode, many others), `GEMINI.md`, `.cursorrules` |
| **Memory** | auto-memory / `MEMORY.md` | varies; often absent — put durable facts in the repo instead |
| **Procedures** | skills | commands / prompts / custom instructions |
| **Hooks** | `settings.json` hooks | per-harness event configs; sometimes absent — fall back to git hooks / CI |
| **Permissions** | `settings.json` | per-harness config; sandbox flags |

Prefer the portable homes: project facts in `AGENTS.md` (mirror or symlink the harness-specific name to it), procedures in versioned files the repo carries, scar tissue in `docs/` and retros. Reserve harness-native layers for what genuinely needs them (hooks, permissions, per-user memory). *The repo is the only harness everything can read.*

## Rules

### The disciplines are model-invariant. Only the calibration moves
**Why:** Every rule in these playbooks targets a structural property of the partnership — cold starts, context gaps, prose-vs-evidence — not a deficiency of one model. A better model fails less often and *more convincingly*.
**How to apply:** On a model switch or upgrade, re-tune the qualifier lines (step size in `plan-quality.md`, delegable mechanical judgment in `mental-models.md`), never the rules. What never relaxes: evidence before assertions, retros, blast-radius confirmation, human ownership of taste. If an upgrade tempts you to drop a discipline rather than widen a qualifier, that's the honeymoon talking. The dial-by-dial settings for a *downgrade* — which qualifiers tighten, and in which direction — are in `model-calibration.md`.

### Pick the model tier by the shape of the work, not the size of the diff
**Why:** Mechanical fan-out behind good gates tolerates a cheap tier; taste, voice, and synthesis reward the top tier even for a twenty-line diff. No gate can catch a persona drifting toward generic — the quality has to be in the generation, not the filter.
**How to apply:** Orchestration, dispatch bookkeeping, mechanical refactors, scaffolds against a tight interface → cheaper tier plus gates. Voice work, judgment-heavy synthesis, N-similar-outputs-that-must-not-blur → top tier. Case-study precedent: a mid-tier dispatcher coordinating top-tier per-persona writing dispatches — *"the model needed to hold five distinct voices in mind and not bleed them into each other."*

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

### Trust harness claims the way you trust "tests pass": with evidence
**Why:** The harness is software. Edit tools have reported success without persisting (shipped: route components nothing routed to). CLIs have returned a 20-char slice of a 64-char secret, exit code zero. Sandboxes can't always kill what they spawn. CI providers have billing disputes on your ship day.
**How to apply:** For harness operations whose silent failure is expensive, verify with an independent read: `git diff` after the edit, a length check on the sourced secret, the API call that shows the protection object. Keep a rehearsed manual fallback for every automated rail (see `workspace.md`) and a tracker-independent place to persist a found bug.

## Pins

- *Upgrade the model, keep the discipline. Re-tune the qualifiers, never the rules.*
- *Gates can judge mechanics, so mechanics can go cheap. Nothing but the model judges voice, so voice goes expensive.*
- *File knowledge by layer, not by filename. The repo is the only harness everything can read.*
- *The harness is part of the environment that matters. Verify it like one.*

## See also

- `model-calibration.md` — the downgrade checklist: the concrete dial settings this file's first rule promises
- `workspace.md` — what belongs in each layer
- `verification.md` — the evidence discipline this extends one layer down
- `parallel-agents.md` — model-tier choices for dispatched work
- `two-model-loop` skill — the executable form of the two rules above
