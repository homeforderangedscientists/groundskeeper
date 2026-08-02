# Agent Playbooks — Index

Rule-first extracts from the engineer-agent playbook (second edition) and the DevOps playbook — plus forward-authored playbooks banked ahead of the narrative editions (`model-calibration.md`) — sized for agent context windows. Load the topic you need, not the whole book. Each playbook is 30–110 lines of imperatives with a `Why` and `How to apply`; no narrative, no field notes. The practice is model- and harness-portable — see `models-and-harnesses.md` if you are not running in Claude Code.

**If you are an agent:** read this index, pick the playbooks that apply to your task, and load them. Cross-references between playbooks are fine — follow them when the task straddles topics.

**Skill dependencies:** Five playbooks (`the-loop`, `plan-quality`, `verification`, `retros`, `parallel-agents`) assume the `superpowers` plugin is installed. See `prereqs.md` for the full manifest and update protocol. The other thirteen playbooks stand alone.

## Engineer + agent (how to work with me)

- [mental-models.md](mental-models.md) — How to think about me: cold-start briefing, delegate the task not the understanding, where my judgment is strong vs weak, agent-authored content as a first draft of the world.
- [models-and-harnesses.md](models-and-harnesses.md) — What changes across models (Claude/GPT/GLM/Qwen) and harnesses (Claude Code/Codex/opencode/Cursor), and what never does. The layer-mapping table; model tier by shape of work; verify harness claims.
- [model-calibration.md](model-calibration.md) — The downgrade checklist: which dials move when the model tier drops (step size, fan-out, bootstrap, delegation altitude) and which never do (evidence). Trust shifts from the model to the gates.
- [workspace.md](workspace.md) — Instructions file vs memory vs skills vs hooks vs harness config: which layer each kind of knowledge belongs in. Manual fallbacks for automated rails.
- [the-loop.md](the-loop.md) — First conversation + the core loop: explore → brainstorm → plan → TDD → verify → commit → retro. Elicitation. Nested cycles.
- [memory-and-skills.md](memory-and-skills.md) — Memory hygiene (four types, stale-is-worse-than-none, beliefs carry probes, neighbor's scars) and when to promote a correction into a skill.
- [verification.md](verification.md) — Load-bearing. "Tests pass" ≠ "feature works." Evidence before assertions. The revert question. Verify the wire, not the fixture. Verify in the environment that matters.
- [trust-boundaries.md](trust-boundaries.md) — Blast radius, scoped authorization, investigate-not-delete, secrets hygiene, pre-registered experiments on non-negotiables.
- [diagnosis.md](diagnosis.md) — Build the lab before the fix. Read the trace before believing the issue. Hunt a fixed bug's siblings. Exploration mode ≠ production mode.
- [failure-modes.md](failure-modes.md) — Seven failure shapes (plus the human-antecedent closing note) + the rescue protocol when the partnership is broken.
- [parallel-agents.md](parallel-agents.md) — Fan-out rules, worktrees, merge points, two-stage review, subagent accountability, isolating report-only fleets.
- [plan-quality.md](plan-quality.md) — No placeholders, 5-minute steps, cover the spec and match the codebase, predict the failing output, descope explicitly.
- [audits.md](audits.md) — Scheduled audits, claims downstream of code, the seam-diffing agent fleet, probe the gate.
- [retros.md](retros.md) — Second load-bearing chapter, paired with verification. Write them in voice, at cycle close and after surprises, with an extractable lesson. Arc-not-tag; write the reversal down.

## DevOps (making the pipeline boring)

- [pipeline-foundation.md](pipeline-foundation.md) — Git-flow, conventional commits, `.gitignore`/`.dockerignore`, VERSION file, multi-stage Dockerfiles, compose parity.
- [ci-and-release.md](ci-and-release.md) — CI skeleton, test/lint/scan gates, actionlint, Docker build validation, release-please.
- [deploy-and-health.md](deploy-and-health.md) — Blue-green deploy, preflight, health endpoints (the `/health` vs `/api/v1/health` split), deploy manifest, smoke tests.
- [devops-gotchas.md](devops-gotchas.md) — Cross-cutting traps: bash script buffering, GitHub Actions token scope, Slack mrkdwn ≠ Markdown, docker port mappings, build-arg plumbing.

## When multiple playbooks apply

Task-to-playbook map for common situations:

| Task | Load these |
|---|---|
| Implementing a feature | `the-loop.md`, `plan-quality.md`, `verification.md` |
| Debugging an unexpected bug | `verification.md`, `diagnosis.md`, `failure-modes.md` |
| A bug class that keeps coming back | `diagnosis.md` |
| Running parallel agents | `parallel-agents.md`, `plan-quality.md` |
| Writing a retro | `retros.md` |
| Something destructive (delete, force-push, drop) | `trust-boundaries.md`, `failure-modes.md` |
| Handling credentials / secrets in-session | `trust-boundaries.md`, `devops-gotchas.md` |
| Setting up a new project | `pipeline-foundation.md`, `workspace.md`, `ci-and-release.md` |
| Deploying | `deploy-and-health.md`, `devops-gotchas.md`, `verification.md` |
| Fixing CI | `ci-and-release.md`, `devops-gotchas.md` |
| Correcting drift mid-session | `the-loop.md`, `memory-and-skills.md` |
| Auditing (security, docs-truth, visual) or probing protections | `audits.md`, `parallel-agents.md` |
| Pre-code product elicitation | `the-loop.md`, `mental-models.md` |
| Running in a non-Claude harness or switching models | `models-and-harnesses.md`, `workspace.md` |
| Downgrading model tier or onboarding an unfamiliar model | `model-calibration.md`, `models-and-harnesses.md` |
| Splitting work across two model tiers (planner/executor) | `models-and-harnesses.md`, `model-calibration.md` |

## Conflict resolution

If a playbook conflicts with the project's `CLAUDE.md`, a skill the user invoked, or a direct user instruction — **the user wins, always.** These playbooks are defaults, not overrides.
