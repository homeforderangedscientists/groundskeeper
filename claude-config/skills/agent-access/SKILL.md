---
name: agent-access
description: Use when giving an AI agent access to an app you run — building an MCP server, an OAuth sign-in and consent flow for agent clients, agent-callable read/write tools, or a connections page with disconnect — and when reviewing or switching on such a feature. Spike with the real client, add-only writes, strict bounded input, retry-safe logged writes, revocation that wins the race.
---

# Agent Access

The rules are in `${CLAUDE_PLUGIN_ROOT}/playbooks/agent-access.md`. Read it before designing or reviewing. This file restates none of them.

## Apply when

- An app is about to get an MCP endpoint, or tools an agent will call
- An OAuth server, consent page, or token storage is being added for agent clients
- Reviewing agent-facing tools someone else built
- An agent-access feature is about to be switched on in production

## Order of work

1. Read the playbook. This is consequential work: full loop and independent review (`two-model-loop`).
2. Before the design is final, run the spike the playbook describes with the real client, and put its results in the design doc.
3. Settle with the engineer what an agent may and may not do to existing data. Record their answers as their decisions, yours as proposals.
4. Plan the groundwork the playbook describes as its own release, ahead of any agent route.
5. Build behind a flag that is off by default. The hostile cases the playbook names are written as tests, not left as review comments.
6. Work the playbook's checklist and paste the command and output for each probe (`verification-semantics`).
7. Switching it on is a production change: follow `${CLAUDE_PLUGIN_ROOT}/playbooks/deploy-and-health.md` — *Switching a feature on* — state what is about to happen, and wait for an explicit yes (`trust-boundaries`).
