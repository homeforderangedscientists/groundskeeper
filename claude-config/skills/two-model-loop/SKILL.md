---
name: two-model-loop
description: Use for consequential work, and before calling any multi-file change done — routes planning, execution, and independent review across model tiers by named role. Works out which seat the main session is in, so a planner-tier session does not dispatch a planner and an executor-tier session does not grade itself.
---

# The Two-Model Loop

Different tiers are good at different things, and nobody should be the only reviewer of their own work. `models-and-harnesses.md` states both rules; this skill gives them hands. Playbooks are in `${CLAUDE_PLUGIN_ROOT}/playbooks/`.

Three roles, bound to models in the harness's role files:

| Role | Does | Constraint |
|---|---|---|
| `gk-planner` | Explores and authors the plan | Read-only |
| `gk-executor` | Implements one assigned step | Owns only its assigned files |
| `gk-reviewer` | Reviews the diff against the plan | Read-only, fresh context |

Under a Claude Code plugin install the roles are namespaced (`groundskeeper:gk-reviewer`). A copy in `~/.claude/agents/` takes the bare name — that copy is also where you re-point a role at a different model, since plugin files are replaced on update.

## Step 1 — work out your seat

The seat is which tier the main session is running. It used to be declared in this file's frontmatter; a declaration goes stale the day someone changes their default model, so derive it instead, every time:

1. **What model are you?** Your system prompt or the harness status line says. Do not guess.
2. **What is the planner role bound to?** Read the `model` line of the `gk-planner` role file (`~/.claude/agents/`, the plugin's `agents/`, or `~/.codex/agents/`).
3. **Compare.** Same model, or the same tier → you are in the **planner seat**. A lower tier → you are in the **executor seat**.

Tier ranks as of 2026-11 (re-check on every model generation — vendors reuse tier names with a different rank, and a number bumped in place can demote a role silently):

| Vendor | Planner tier | Executor tiers |
|---|---|---|
| Anthropic | `fable` | `opus`, `sonnet`, `haiku` |
| OpenAI | `gpt-6.2-astra` | `gpt-6.2-sol`, Luna |

State the seat in one line before routing ("planner seat: running fable, gk-planner is bound to fable").

## Step 2 — size the work

Use the tiers in `the-loop.md`. Trivial and routine work does not run this loop: implement, verify, commit, and say that is what you are doing. Everything below is for **consequential** work — and the review step also applies to any change that grew to several files, whatever it was called at the start.

## In the planner seat

You are the strongest model available. Dispatching `gk-planner` would hand your job to a copy of yourself with less context.

1. **Explore and plan yourself.** Written plan, through `plan-quality-rubric`.
2. **Implement.** Do it yourself when the work is coupled or judgment-heavy. Dispatch `gk-executor` when it is mechanical or parallel: one step per agent, a disjoint set of files each, and tell it the check that proves the step (`parallel-agents-topology` before any fan-out).
3. **Get one independent review before calling it done.** You wrote or directed all of it, so you are the one model that cannot review it. See "The review" below.

## In the executor seat

You are the weaker orchestrator deciding when to escalate, which is the wrong direction (`model-calibration.md`). Compensate by treating this as a checklist, with a todo per item.

1. **Before the first edit, dispatch `gk-planner`.** Hand it the task and the load-bearing files, and tell it which model will execute so it sizes the steps for you. Do not start editing while waiting.
2. **Execute the plan yourself.** Follow the steps in order. If the plan is wrong, stop and say so rather than improvising past it.
3. **Before calling anything done, get the review.**
4. **Act on the verdict.** CHANGES REQUESTED means changes, not a rebuttal. If you disagree on technical grounds, say why with evidence — but do not simply proceed.

## The review

One review, chosen for independence. A review is independent to the degree that the reviewer cannot edit, has not read the author's reasoning, and is not the author's model. In rising order:

1. **`gk-reviewer`** — read-only, fresh context, planner tier. Give it the diff and the plan, and *not* your summary of what you did. Plan-aware, so it is the one to use for "does this deliver what was asked."
2. **The harness's built-in diff review** (`/code-review`; `/security-review` for a security surface) — a separate review pass over the diff, with no plan. How separate its context is from yours depends on the harness and the effort level you run it at; treat it as weaker independence than route 1 unless you have checked. Use it for "what is wrong with this code," or when there was no written plan.
3. **The other vendor's top tier**, where both harnesses are installed — the only option whose blind spots are not yours. From Claude Code, something like `codex exec -s read-only "Review the diff on this branch against <plan file>. Report findings as file:line; do not edit."`; from Codex, the mirror image with `claude -p`. Check the other CLI's current flags before relying on this line; it was written without that CLI installed to test against.

Pick one by the question you need answered. Do not run two that share a model, a context, and a brief and count it as two reviews. One is the floor for work you wrote yourself. Work you *delegated* (a subagent, a wave) has two different questions — did it deliver the spec, and is the code sound — and gets one reviewer for each (`parallel-agents.md`).

The reviewer's verdict is the evidence. Your summary of your own work is not.

## What backs this up

`role-routing-ledger.sh` records edits (as a hash of the path, never the path) and reviews per session; `role-routing-nudge.sh` nudges at turn end when a session edited several distinct files with no review recorded. Any of the three review routes above satisfies it. The threshold (`GK_REVIEW_MIN_FILES`, default 4) is a crude stand-in for the risk tiers: it is a backstop for a forgotten review on real work, not a substitute for sizing the work, and it cannot tell whether the review was any good.

When the nudge fires on work that really was routine, say so and move on. That is the intended escape, and saying it out loud is the point.
