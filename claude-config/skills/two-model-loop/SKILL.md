---
name: two-model-loop
description: Use when implementing anything non-trivial — routes planning and review to the planner-tier model and implementation to the executor tier, so the tier split happens without being remembered. Use at the start of a feature, before the first edit, and again before calling work done.
seat: executor
---

# The Two-Model Loop

Different tiers are good at different things. `models-and-harnesses.md` says to
pick the tier by the shape of the work; this skill is that rule with hands.

## The seat

`seat: executor` in this skill's frontmatter declares which tier holds the main
session. **Flipping the seat is a one-line edit to that value and nothing else.**
The role files are identical in both seats.

- `seat: executor` — the main session is the executor tier. It dispatches *up*
  to `gk-planner` and `gk-reviewer`. This is the current setting, because the
  Codex launch model is not currently under our control.
- `seat: planner` — the main session is the planner tier. It plans and reviews
  itself, and dispatches *down* to `gk-executor` to implement.

Read the seat before routing. Do not assume it.

## In the executor seat

You are the weaker orchestrator deciding when to escalate, which is the wrong
direction (`model-calibration.md`). Compensate by following this as a checklist,
not as advice. Create a todo per item.

1. **Before the first edit, dispatch `gk-planner`.** Hand it the task and the
   load-bearing files. Do not start editing while waiting, and do not skip this
   because the task "looks small" — small tasks with hidden coupling are exactly
   what a planner-tier read catches.
2. **Execute the plan yourself.** You are the executor. Follow the steps in
   order. If the plan is wrong, stop and say so rather than improvising past it.
3. **Before calling anything done, dispatch `gk-reviewer`.** Give it the diff
   and the plan. Its verdict is the evidence, not your own summary of your own
   work.
4. **Act on the verdict.** CHANGES REQUESTED means changes, not a rebuttal. If
   you disagree on technical grounds, say why with evidence — but do not simply
   proceed.

## In the planner seat

1. Explore and plan yourself.
2. Dispatch `gk-executor` per plan step, one step per agent. Assign each a
   disjoint set of files.
3. Review the returned diffs yourself before integrating.

## When to skip

Skip the loop for typo fixes, one-line config edits, and questions that involve
no edit at all. If you skip it, say so and say why — a silent skip is
indistinguishable from forgetting.

## What backs this up

`role-routing-ledger.sh` records edits and reviewer dispatches per session, and
`role-routing-nudge.sh` nudges at turn end if you edited without a review. The
hooks are a backstop for when this checklist is forgotten; they are not a
substitute for following it, and they cannot tell whether the review was good.

Load `~/.claude/playbooks/models-and-harnesses.md` for the tier-by-shape-of-work
rule this skill executes, and `~/.claude/playbooks/model-calibration.md` for what
changes when a tier moves.
