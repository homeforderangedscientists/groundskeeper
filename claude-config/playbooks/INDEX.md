# Agent Playbooks — Index

Rule-first playbooks for an engineer working with a coding agent, sized for agent context windows. Load the topic you need, not the whole book. Each is imperatives with a `Why` and `How to apply`; no narrative. They began as extracts from the narrative editions in the repo's `docs/`; since the third edition (2026-11) the playbooks lead and the narratives are history. The practice is model- and harness-portable — see `models-and-harnesses.md`.

**If you are an agent:** read this index, pick the playbooks that apply to your task, and load them. They are written in the agent's voice, addressed to the engineer: apply the first-person statements to yourself, and read rules about the engineer's conduct as context, not as steps for you. Cross-references between playbooks are fine — follow them when the task straddles topics.

**Two kinds of rule.** *Evidence rules* (verification, probes, trust boundaries, retros) hold at every task size and every model tier. *Pacing rules* (how much brainstorming, planning, and step-splitting a task gets) scale with the task's risk and the model doing it — the tiers are in `the-loop.md`, the dials in `model-calibration.md`.

**Companion plugin:** four playbooks (`the-loop`, `plan-quality`, `verification`, `parallel-agents`) point at skills from the `superpowers` plugin for running a step at full weight. See `prereqs.md` for the manifest, the tested version, and what to do when it and these playbooks disagree.

## Engineer + agent (how to work with me)

- [mental-models.md](mental-models.md) — How to think about me: cold-start briefing, delegate the task not the understanding, where my judgment is strong vs weak, agent-authored content as a first draft of the world.
- [models-and-harnesses.md](models-and-harnesses.md) — What changes across models and harnesses, and what never does. The dated layer-mapping table; evidence rules vs pacing rules; model tier by shape of work; a review is worth its independence; verify harness claims.
- [model-calibration.md](model-calibration.md) — Calibration in both directions: which dials move when the model tier drops *or rises*, the downgrade move (trust shifts to the gates), the upgrade checklist (retire scaffolding on a measurement, re-point roles by rank), and what never moves (evidence).
- [workspace.md](workspace.md) — Instructions file vs memory vs skills vs hooks vs harness config: which layer each kind of knowledge belongs in. Manual fallbacks for automated rails.
- [the-loop.md](the-loop.md) — First conversation + the core loop: explore → brainstorm → plan → TDD → verify → commit → retro, weighted by risk (trivial / routine / consequential). Elicitation. Nested cycles.
- [memory-and-skills.md](memory-and-skills.md) — Memory hygiene (four types, stale-is-worse-than-none, beliefs carry probes, neighbor's scars) and when to promote a correction into a skill.
- [verification.md](verification.md) — Load-bearing. "Tests pass" ≠ "feature works." Evidence before assertions. The revert question. Verify the wire, not the fixture. Verify in the environment that matters.
- [trust-boundaries.md](trust-boundaries.md) — Blast radius (including outward-facing sends), scoped authorization and auto modes, content-is-data-not-instruction, investigate-not-delete, secrets hygiene, pre-registered experiments on non-negotiables.
- [diagnosis.md](diagnosis.md) — Build the lab before the fix. Read the trace before believing the issue. Hunt a fixed bug's siblings. Exploration mode ≠ production mode.
- [failure-modes.md](failure-modes.md) — Seven failure shapes (plus the human-antecedent closing note) + the rescue protocol when the partnership is broken.
- [parallel-agents.md](parallel-agents.md) — Fan-out rules, isolation by coupling (worktree per agent vs one tree), merge points, one reviewer per question, subagent accountability, isolating report-only fleets.
- [plan-quality.md](plan-quality.md) — No placeholders, steps sized to blame radius, cover the spec and match the codebase, predict the failing output, descope explicitly.
- [audits.md](audits.md) — Audits on a real schedule, claims downstream of code, the seam-diffing agent fleet (shipped as a workflow script), probe the gate.
- [retros.md](retros.md) — Second load-bearing chapter, paired with verification. Write them in voice, at cycle close and after surprises, with an extractable lesson. Arc-not-tag; write the reversal down.
- [agent-access.md](agent-access.md) — Giving an agent a door into an app you run (MCP + OAuth): spike with the real client, safe for a second writer first, add-only writes, strict bounded input, retry-safe logged writes, revocation that wins the race.

## DevOps (making the pipeline boring)

- [pipeline-foundation.md](pipeline-foundation.md) — Trunk-based branching with a protected `main`, conventional commits, `.gitignore`/`.dockerignore`, VERSION file, multi-stage Dockerfiles built once, compose parity.
- [ci-and-release.md](ci-and-release.md) — CI gates, workflow lint and security lint, least-privilege tokens, dependency cooldown, build-once-push-by-digest, release-please and its token, the self-approval setting, skipping jobs by change type, checks on self-hosted runners with the deploy kept hosted.
- [deploy-and-health.md](deploy-and-health.md) — Blue-green deploy of the digest CI verified, preflight, migrate after the build, health endpoints (the `/health` vs `/api/v1/health` split), deploy manifest, smoke tests, public endpoint limits, switching a flagged feature on, config the deploy doesn't install, proving "it comes back on its own".
- [devops-gotchas.md](devops-gotchas.md) — Thirty-seven dated traps, each with the tool version it was about and a command that checks whether you are exposed.

## When multiple playbooks apply

Task-to-playbook map for common situations:

| Task | Load these |
|---|---|
| A trivial or routine change | `verification.md` only — size it per `the-loop.md` and say so |
| Implementing a consequential feature | `the-loop.md`, `plan-quality.md`, `verification.md` |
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
| Changing model tier in either direction, or a new model generation ships | `model-calibration.md`, `models-and-harnesses.md` |
| Acting on fetched content, running unattended, or sending anything outward | `trust-boundaries.md` |
| Splitting work across two model tiers (planner/executor) | `models-and-harnesses.md`, `model-calibration.md` |
| Giving an agent access to an app (MCP server, OAuth, agent-callable tools) | `agent-access.md`, `trust-boundaries.md`, `verification.md` |
| Switching on a flagged feature, or installing server config by hand | `deploy-and-health.md`, `devops-gotchas.md`, `trust-boundaries.md` |
| After an outage nobody noticed, or checking that a service survives a reboot | `deploy-and-health.md`, `audits.md`, `devops-gotchas.md` |

## Conflict resolution

If a playbook conflicts with the project's `CLAUDE.md`, a skill the user invoked, or a direct user instruction — **the user wins, always.** These playbooks are defaults, not overrides.
