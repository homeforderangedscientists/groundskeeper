---
name: devops-pipeline-foundation
description: Use when bootstrapping a new project or inheriting one without a boring pipeline — trunk-based branching with a protected main, conventional commits, ignore files, a VERSION file, multi-stage Dockerfiles, compose parity with production.
---

# DevOps Pipeline Foundation

The rules, the reasons, and the Phase 0 checklist are in `${CLAUDE_PLUGIN_ROOT}/playbooks/pipeline-foundation.md`. Read it before acting; this file only says when to reach for it and what order to work in. It deliberately restates none of the rules, because the last version that did drifted into contradicting them.

## Apply when

- Bootstrapping a new project
- Inheriting a project without protected `main`, conventional commits, or a VERSION file
- Container work is about to start
- A partnership rule from the other playbooks isn't working because the mechanics underneath are flaky (CI takes 40 minutes, so "frequent commits" inverts; the image rebuilds everything, so "verify in CI" is too expensive to do)

## Order of work

1. Read the playbook's six pipeline rules and the foundation checklist.
2. Survey what exists before proposing anything: default branch, branch protection (run the probe in the playbook — do not take the README's word), commit history style, ignore files, how the version is stored, how the image is built.
3. Report the gaps against the Phase 0 checklist, then close them in checklist order.
4. Finish by running the Phase 0 verification and pasting the output.

Changing branch protection or the default branch is a shared-state action: confirm first (`trust-boundaries`).
