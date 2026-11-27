---
name: memory-hygiene
description: Use at cycle/release close (budget a memory pass), when a memory line turns out stale or wrong, when re-typing the same correction for the third time, or before trusting any memory that asserts a protection or property of the world (branch rules, backups, monitoring, "X reads Y"). Four memory types, probe-attached beliefs, save-the-why, third-correction promotion.
---

# Memory Hygiene

Load `${CLAUDE_PLUGIN_ROOT}/playbooks/memory-and-skills.md` for the full playbook.

Memory is what makes the loop stick from Tuesday to Thursday. Stale memory is worse than none: an agent with no memory asks; an agent with stale memory acts — confidently, on last quarter's facts.

## Apply when

- Closing a cycle or release — budget a memory pass, bias toward deletion
- A memory line just proved stale or wrong — fix or delete it *this turn*, not "later"
- You caught yourself typing the same correction for the third time — that's the promotion line
- About to rely on a memory asserting a protection or world-property that has no attached probe

## The rules

1. **Four types, different staleness.** User preferences (years) / feedback corrections (months) / project state (weeks) / reference pointers (permanent). Write the type on every memory; mixing them produces a junk drawer nobody trusts. Where the harness has native typed memory, the type is already in each file's frontmatter — use the native store and its index rather than a parallel one.
2. **A belief you've never probed is a hypothesis, not a memory.** For any line asserting a protection (branch rules, backups, monitoring, "X reads header Y"), attach the command whose output proves it, and run it at write time and at audit time (`systematic-audit`). No cheap probe? Mark the line unverified.
3. **Save the why, not just the rule.** Every feedback memory carries a **Why** and a **How to apply** line — a rule without its scar is unfollowable dogma the moment the world moves.
4. **Don't memorize what one grep finds.** File paths, function names, anything a test asserts — the code is the source of truth and memory will silently disagree with it after the next rename.
5. **Third correction → promote.** First is a one-off, second a pattern, third the elbow: stop and decide — skill, hook, or infrastructure change (rip out what makes the mistake possible). The harness's skill-authoring tooling handles the mechanics; `superpowers:writing-skills` the discipline. Add an eval case for the new skill at the same time, so the next prune can measure whether it changes anything.
6. **File your neighbor's scars, keyed to the trigger** that will make them yours ("when we bump X past Y") — fleets inherit scars through instructions files the way they inherit Dockerfiles.
