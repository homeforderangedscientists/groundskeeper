---
name: parallel-agents-topology
description: Use before dispatching 2+ agents in parallel — the topology decisions that make parallel work survivable. File-boundary ownership, interface first, merge points, isolation by coupling, wave order, one reviewer per question. The harness and `superpowers:dispatching-parallel-agents` handle dispatch mechanics; this decides the shape.
---

# Parallel Agents Topology

The rules and their reasons are in `${CLAUDE_PLUGIN_ROOT}/playbooks/parallel-agents.md`. Read it before a fan-out. This file is the pre-flight: the decisions to make, in order, and the checklist to clear. **You can't out-discipline a bad topology.**

First question, before any of it: does this need more than one agent? A fan-out costs a briefing per agent and a merge at the end, and each agent knows only what its brief says. Two coupled tasks are faster in one context.

## Decisions, in order

1. **What is independent?** Group by file overlap, not issue priority. If B needs A's output, they are sequential even when the files don't overlap.
2. **What is the interface?** Write it before fan-out and freeze it for the duration.
3. **What are the merge points?** Shared files (config registry, entrypoint, integration test, dependency manifest) belong to nobody during the fan-out and are updated in one single-threaded pass afterward.
4. **Which isolation?** Independent tasks → harness-managed worktree per agent, a branch each, a pull request as the merge point. A tightly coupled wave landing together → one worktree, non-overlapping files per agent. Report-only agents still get their own copy: "report-only" is a job description, not a sandbox.
5. **What order?** Trivial items first, as a load test of the build and test harness; complex last.
6. **Who reviews, and for what?** One reviewer per question, none fed the implementer's summary: `gk-reviewer` for spec compliance (it reads the plan), the harness's built-in diff review for code quality. Choose; don't stack.

If any worktree will start a service, give it an explicit compose project name and port block first (`devops-gotchas` #27).

## Fan-out checklist

1. File map first — every file assigned to exactly one writer.
2. Merge points listed separately — owned by nobody during phase 1.
3. Interface frozen — written before fan-out, immutable during phase 1.
4. Wave order set — trivial → moderate → complex.
5. Re-entry plan — if an agent reports "I couldn't do X," who picks that up?
6. Gate list — which automated gates run on the merged result? If "none," reduce fan-out until a human can read everything.
7. Review stages — who runs spec-compliance, who runs code-quality, and confirm neither reads the implementer's summary first.
8. Merge-pass close-out — read the final diff against the commit message; the controller owns the history's truthfulness.

A fan-out that recurs should become a saved workflow script, so its shape stops depending on memory: `${CLAUDE_PLUGIN_ROOT}/workflows/audit-fleet.js` is the worked example.

Worked example — a four-agent report-only fan-out with a single-writer merge point, and what the topology prevented: [examples/four-agents-one-pen.md](examples/four-agents-one-pen.md).
