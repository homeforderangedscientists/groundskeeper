---
name: systematic-audit
description: Use when running an audit (security, docs-truth, visual, dependency), when a few weeks have passed since the last one, when publishing outward claims (README, privacy policy, marketing copy), or when a "protection" (branch rules, backups, monitoring, rate limits) has never been tested. Scheduled audits, the seam-diffing agent fleet, claims-downstream-of-code, probe-the-gate.
user-invocable: true
argument-hint: "[audit type: security | docs-truth | visual | dependency | all]"
---

# Systematic Audit

Load `${CLAUDE_PLUGIN_ROOT}/playbooks/audits.md` for the full playbook.

A reviewer checks that a change is correct. An auditor asks what's wrong with what's already shipped — including what's already *written*. Whole defect categories generate no bug reports; they're found only by deciding to look.

## Apply when

- Scheduling or running an audit pass (security, visual, docs-truth, accessibility, dependency)
- Publishing or editing outward claims: README, privacy policy, marketing copy, PRD
- A protection is being *relied on* that has never been probed
- It's been a few weeks since anyone diffed the written record against reality

## The audit fleet (seam-diffing)

Dispatch a small parallel fleet of **report-only** agents, each in an **isolated checkout** (see `parallel-agents-topology` — report-only is a job description, not a sandbox):

1. **Docs-vs-code** — every claim in README/docs/policy: still true? Command output or citation per claim.
2. **Security posture** — protections list, probe each; defaults direction (`trust-boundaries`); secrets in history; header/comment claims grepped against actual consumers.
3. **Debt & dependencies** — manifest vs lockfile drift, outdated pins, licenses, dead config.
4. **DevOps** — CI gates still gating, deploy manifest current, health endpoints honest, monitoring actually observed (fire a test error through it).

Each agent reports ~1–2k words; synthesize to one screen; file *everything* as tickets; fix in a themed cycle. Case-study numbers: four agents, ten minutes, eighteen issues. *"The rot itemizes faster than it accumulates if you measure it at all."*

This fleet is shipped as a saved workflow script: `${CLAUDE_PLUGIN_ROOT}/workflows/audit-fleet.js` runs the four auditors and then an adversarial verification pass on every finding. Running a workflow spawns several agents, so do it when the engineer has asked for an audit or for a workflow, not on your own initiative.

**Put it on a real schedule.** "A few weeks have passed" is a trigger nobody is watching. Offer to schedule the audit (`/schedule` for a monthly cloud task, or a CI cron) so it runs whether or not anyone remembers. A scheduled audit runs unattended over the whole repo: give it read-only credentials and have it file findings, never fix them.

## Claims must be downstream of code

Before publishing any outward claim, verify it against the running system. Aspirational text formatted as fact is a liability for exactly as long as it's unimplemented (a policy once claimed backups never purchased and analytics never installed). When the PRD and the code disagree, fix the side a user can verify first. If you want to publish something better, build it first.

## Probe the gate

A protection you've never tested is a protection you don't have — a working gate and a missing one look identical until the day it matters. For each believed protection, run the probe that proves it:

- Branch protection → the API call that returns the protection object (one project's returned `404: Branch not protected` after weeks of confident documentation)
- Backups → a test restore
- Rate limits → a request that should be limited
- Alerts/error tracking → a deliberate error that should arrive
- "X reads header Y" → the grep that finds the consumer

Attach each probe command to the belief (memory / instructions file) so the next audit re-runs it mechanically. A protection with no possible probe counts as absent in risk decisions.

## Run sheet

The judgment above, as steps. Do them in order; don't skip silently.

1. **Name the audit type and scope** in one sentence: which repo(s), which claims, which protections. Write it down before dispatching anything.
2. **Enumerate the beliefs to probe.** Grep the instructions file, memory, README, and policy docs for assertions about protections or properties ("protected", "backed up", "monitored", "rate limit", "reads header"). Each becomes a line: *belief → probe command → expected output*.
3. **Run every probe. Paste every output.** A belief with no output next to it is unverified, and says so in the report.
4. **Dispatch the fleet** — up to four report-only agents (docs-vs-code, security posture, debt & dependencies, DevOps), each told: report findings as `claim | evidence | severity`, cite a command output or file:line per finding, change nothing.
5. **Isolate the fleet**: disposable checkout or worktree per agent; if sharing the tree, capture `git status --porcelain` before dispatch and diff it after. Any delta is itself a finding.
6. **Synthesize to one screen.** Dedupe, rank by blast radius, file *everything* as tickets — including the ones you'll never fix; unfixed-and-filed beats undiscovered.
7. **Attach each surviving probe to its belief** (memory / instructions file) so the next audit re-runs it mechanically.
8. **Close with a retro line**: what rotted since last audit, and which seam it hid in.

## What the human keeps

The fleet mechanizes the seams. Two things stay human: the *decision to look* (no bug report will ever request an audit), and the *reading of the findings* (which ticket matters, which "accessible but ugly" is actually ugly). Taste surfaces — visual consistency, voice, UX seams — get walked by the human, both themes, both form factors.
