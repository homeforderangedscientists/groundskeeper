---
name: devops-deploy-and-health
description: Use when wiring up deploys, writing health endpoints, or verifying a release in production — blue-green deploy from the image digest CI verified, preflight checks, the /health vs /api/v1/health split, deploy manifest, smoke tests, rollback — and when switching on a flagged feature, installing server config by hand, or checking that a service comes back after a reboot.
---

# DevOps Deploy and Health

The deploy sequence, the health endpoint contract, the manifest, and the verification checklist are in `${CLAUDE_PLUGIN_ROOT}/playbooks/deploy-and-health.md`. Read it before acting. This file restates none of them — an earlier version did, and ended up telling agents to remove the rollback color the playbook says to keep.

## Apply when

- Setting up a deploy pipeline for the first time
- Writing or fixing a health endpoint
- A deploy "succeeded" but the feature is broken
- You need to prove which version is running in production
- A flagged feature is about to be switched on, or a config file is about to be copied onto a server
- An outage went unnoticed, or nobody has watched the service come back from a reboot

## Order of work

1. Read the playbook, including the Track A / Track B split — the ordering traps differ.
2. Establish what is deployed now from evidence: the full health endpoint's body and the deploy manifest, not the CI log.
3. For a new or changed deploy path: follow the playbook's sequence exactly. The order of pull, health-check, pre-flip smoke test, flip, post-flip smoke test is the design; so is leaving the old color running.
4. For verifying a release: work the playbook's deploy verification checklist and paste each command with its output (`verification-semantics` for whether the evidence matches the claim).

Deploying to production, flipping traffic, and changing DNS or TLS are Irreversible-row actions: state what is about to happen and wait for an explicit yes (`trust-boundaries`).
