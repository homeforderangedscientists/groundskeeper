---
name: devops-ci-and-release
description: Use when designing CI gates or wiring release automation — workflow lint and security lint, least-privilege permissions, SHA-pinned actions, real-dependency tests, scans, build-once-push-by-digest, release-please and its token, skipping jobs for docs-only changes, moving checks to self-hosted runners while the deploy stays hosted. For watching a PR's checks and fixing a red run, the harness built-in does that.
---

# DevOps CI and Release

The rules, the job graph, the release flow, and the verification checklist are in `${CLAUDE_PLUGIN_ROOT}/playbooks/ci-and-release.md`. Read it before acting. This file restates none of them.

## Apply when

- Setting up CI for a new project, or adding a gate
- Wiring release automation (manual version bumps, manual changelogs, a Release that never triggers a deploy)
- Reviewing workflow files for what their tokens can do
- Someone says "just merge it, the check is flaky" — a gate people ignore is worse than no gate; fix it or remove it

For babysitting a specific pull request — watching checks, fixing failures, resolving conflicts — use the harness's own PR-watching command (`/steward` in Claude Code). This skill is about which gates exist and what each one proves.

## Order of work

1. Read the playbook. For each gate, be able to say the one claim it tests.
2. Survey the existing workflows: triggers, `permissions:` blocks, pinned vs floating actions, which token the release step uses, whether the image CI tests is the image that deploys.
3. Report gaps against the playbook's checklist; close them in order, workflow lint first.
4. Before touching release tokens or repository settings, load `devops-gotchas` entries 1, 11, 12 and the self-approval section of the playbook. Those are shared-state changes: confirm first (`trust-boundaries`).
5. Prove the release path end to end once, and paste the evidence.
