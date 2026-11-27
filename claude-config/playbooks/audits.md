# Audits

> A reviewer checks that a change is correct. An auditor asks what's wrong with what's already shipped — including what's already *written*: claims, docs, memory, beliefs. Whole defect categories generate no bug reports; the only way they're found is someone deciding to look.

## Rules

### Schedule audits on purpose
**Why:** Feature work, bug reports, and tests organize attention around changes and complaints. The security hole nobody exploited, the UX seam users route around, the claim nobody re-checked — none of those generate either. Case-study evidence: a scheduled security audit surfaced fifteen issues a year of review walked past; a visual audit produced six UX fixes nothing else found; both out-delivered the feature release before them.
**How to apply:** Put audits on the release calendar as first-class themed cycles with their own retros. One surface per audit: security, visual (both themes, both form factors), docs-truth, accessibility. The audit *is* the release, not a rider on one. *Clause:* **"on the calendar" should mean a scheduler, not an intention.** The seam-diffing fleet below is report-only and needs no judgment to start, so it is exactly the shape of work an unattended run does well: a scheduled agent task (Claude Code's `/schedule`), or a CI cron job, that runs the fleet monthly and files what it finds. The reading stays human. Give the scheduled run read-only credentials — it reads the whole repo and its docs, which is untrusted-input territory (`trust-boundaries.md`).

### Claims must be downstream of code, not upstream
**Why:** Public claims — privacy policies, marketing copy, READMEs — get written aspirationally, and the implementation never catches up while the claim accrues liability. Case study: a policy claiming paid-tier backups (never purchased), no third-party requests (a font CDN on every page), and an analytics provider (never installed) — *"aspirational privacy text is a liability for exactly as long as it's unimplemented."*
**How to apply:** Verify every outward claim against the running system before publishing it, and re-probe at audit time. When the PRD and the code disagree, fix the side a user can verify first. If you want to publish something better, build it first.

### The debt is in the seams. Diff what you wrote down against what's true
**Why:** Under the loop's discipline, the code stays healthy; the rot accumulates *between the artifacts* — docs vs code, memory vs infra, manifest vs lockfile. No seam is anyone's job, which is why they rot. And seam-auditing is read-and-compare work, the shape I'm best at.
**How to apply:** Every few weeks, dispatch a small parallel fleet of report-only agents — one per seam family: docs-vs-code, security posture, dependency/debt, devops config — each instructed to diff the written record against observed reality and *report, not fix*. Synthesize to one screen; file everything; fix in a themed cycle. Isolate the fleet from the working tree (see `parallel-agents.md` — "report-only" describes the assignment, not the side effects). Case-study numbers: four agents, ten minutes, eighteen issues — *"the rot itemizes faster than it accumulates if you measure it at all."*

### Probe the gate. A protection you've never tested is a protection you don't have
**Why:** A working protection and a missing one look identical in normal operation. Beliefs about protections are load-bearing, untested by ordinary activity, and amplified by every document that repeats them. Case study: instructions file, auto-memory, and weeks of PRs all asserted branch protection; the first API call anyone ran returned `404: Branch not protected`.
**How to apply:** Enumerate the protections the project believes it has — branch rules, backups, rate limits, alarms, permission boundaries, error tracking. For each, run the probe that proves it: the API call returning the protection object, a test restore, a request that should be limited, a deliberate error that should page. Attach the probe command to the belief so the next audit re-runs it mechanically. A protection with no possible probe counts as absent in risk decisions. (The error-tracker case: CSP-blocked into silence for five releases — fire a test flare through your observability now and then.)

## The audit fleet template

Dispatch in parallel, report-only, isolated checkout. `workflows/audit-fleet.js` is this template as a saved workflow script — four auditors, then a pass in which a second agent tries to refute each finding, most severe first, up to a cap (it says how many it left unchallenged). It does not de-duplicate across auditors; that is still part of the synthesis:

1. **Docs-vs-code** — every claim in README/docs/policy: still true? Command output or citation per claim.
2. **Security posture** — protections list + probe each; defaults direction; secrets in history; header/comment claims grepped against consumers.
3. **Debt & dependencies** — manifest vs lockfile drift, outdated pins, licenses, dead config.
4. **DevOps** — CI gates still gating, deploy manifest current, health endpoints honest, monitoring observed.

Each agent returns ~1–2k words; human synthesizes to one screen; everything found becomes a ticket.

## Pins

- *Every release that ships only what the bug reports asked for is a release that left work on the table. Audit on purpose.*
- *Publish what the system does. If you want to publish something better, build it first.*
- *The code is watched by the loop; the seams are watched by nobody. Send the fleet down the seams.*
- *A gate you've never rattled is scenery. Rattle every gate on a schedule.*
- *An audit nobody scheduled is an audit nobody ran. Give the calendar entry a cron line.*

## See also

- `memory-and-skills.md` — beliefs carry probes; stale memory
- `failure-modes.md` — failure mode 7, "the workspace lies about state"
- `parallel-agents.md` — isolating report-only fleets
- `verification.md` — the evidence discipline audits generalize
