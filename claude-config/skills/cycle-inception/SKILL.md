---
name: cycle-inception
description: Cycle-opening checklist at project or milestone altitude — gives "cycles nest" executable hands. Use when starting a new project, inheriting one, or opening a new milestone/release cycle after closing the last. Project mode runs elicitation through pipeline foundation; milestone mode runs the latch (retro exists), memory pass, belief probes, delta grill, and the next theme. NOT a loop and NOT for feature-level work — features get the loop itself, weighted by risk.
user-invocable: true
argument-hint: "[project | milestone]"
---

# Cycle Inception

The rule this executes: `${CLAUDE_PLUGIN_ROOT}/playbooks/the-loop.md` — *"Cycles nest. Each level needs a theme, a boundary, and all three phases."* This is the opening phase, as a checklist, at the two altitudes above task level. It runs **once per cycle** — it gates, it doesn't iterate. Work the steps in order; skip a step out loud or pay for it silently.

## Mode: project (new or newly inherited)

1. **Elicitation + full grill.** Run `recite-and-grill full`. Budget a real hour — the corrections here cost one sentence each; the same corrections at message 50 cost a re-prioritized roadmap. If inheriting an existing project, explore first (`the-loop.md`): the codebase knows things the briefing doesn't.
2. **Write down the non-negotiables** — and, for each, what would change your mind (`trust-boundaries.md`, pre-registered challenge). Unwritten restraint gets undone by the next helpful editor.
3. **Seed the workspace layers** (`workspace.md`): stable facts → instructions file; live state → memory; known procedures → skills; non-negotiables that can be mechanized → hooks. Each fact in exactly one layer.
4. **Make the pipeline boring before making features** (`devops-pipeline-foundation`): protected trunk, conventional commits, ignore files, VERSION, CI gates. The pipeline is a precondition, not a feature — every later discipline silently assumes it.
5. **Probe the environment** (`groundskeeper-doctor`, plus any project-specific protections): every claimed protection gets its proving command run, now, before anything relies on it.
6. **Name cycle one**: theme in one sentence, a boundary an outsider would recognize as shippable, and the done-condition written down.
7. **First plan through the gate** (`superpowers:writing-plans`, then `plan-quality-rubric`). No code before this line.

## Mode: milestone (new release/milestone cycle in a running project)

1. **The latch: the previous cycle's retro exists.** If it doesn't, stop and write it first (`retro-discipline`) — opening a cycle without closing the last one is how the loop forgets. This step is not skippable out loud; it is not skippable at all.
2. **Memory pass, deletion bias** (`memory-hygiene`): fix or delete stale lines, check that carried beliefs still have probes.
3. **Probe the beliefs this milestone leans on** (`systematic-audit`, probe-the-gate): re-run the proving commands for any protection or property the new work assumes.
4. **Delta grill.** Run `recite-and-grill delta`. If nothing moved, two sentences and done — the step exists for the cycles where something did.
5. **Name the cycle**: theme, shippable boundary, done-condition, written where the retro will find them.
5a. **If the model or harness changed since the last cycle**, run the upgrade or downgrade move in `model-calibration.md` now: re-point the roles, re-derive the seat, and re-test which pacing rules still earn their place.
6. **First plan through the gate** (`plan-quality-rubric`), then hand off to the loop.

## What this is deliberately not

- **Not a loop.** It runs once per cycle boundary. If you find yourself re-running it mid-cycle, what you actually want is `recite-and-grill delta` (re-scope) or the rescue protocol (`failure-modes-diagnosis`).
- **Not for features.** The task-level loop's explore + brainstorm steps are the comprehension check at that scale. An inception gate on every feature is ritual creep, and ritual teaches the team that gates are theater.
