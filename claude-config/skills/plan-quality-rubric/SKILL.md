---
name: plan-quality-rubric
description: Use after writing a plan for consequential work and before starting implementation — checks whether the plan is actually executable. Catches placeholders, oversized steps, spec-coverage gaps, codebase mismatches, unpredicted test outputs, and missing descope. Complements `superpowers:writing-plans` (which produces the plan) with a quality gate (which validates it).
user-invocable: true
argument-hint: "[plan file or plan to check]"
---

# Plan Quality Rubric

Load `${CLAUDE_PLUGIN_ROOT}/playbooks/plan-quality.md` for the full rubric and template. Apply these checks to the current plan before execution. A written plan is for consequential work; if this plan is longer than the diff it describes will be, say so — that is a finding too. Worked example of a plan that passes all seven checks (with annotations): [examples/passing-plan.md](examples/passing-plan.md) — when a plan's shape is wrong, compare against it before rewriting.

## The seven checks

1. **No placeholders.** Every step contains actual content. No "TBD," no "similar to above," no "implement later," no "add appropriate error handling." A plan you can nod along to but couldn't execute yourself isn't specific enough.

2. **Each step is one verifiable outcome with a named check.** Size it to blame radius: when it fails you know where, and the executor can tell a real pass from a plausible one. For a frontier-tier executor that can be a whole self-contained unit; for a weaker or unfamiliar executor hold a 2–5 minute hard ceiling. Split any step with two independent ways to fail, or one that crosses a system boundary.

3. **The plan covers the spec.** Walk every spec section and point at the task that implements it. A section with no task is not a gap in the plan — it's a gap in the feature.

4. **The plan matches the codebase.** Walk the plan's *nouns* — every file it says to create, every field it names, every function it claims exists — against the actual tree. "Create new test file" for a module that already has one (with a different mock convention) is fiction with good structure. If the plan was written without exploration, do the exploration now.

5. **Cross-system order-of-operations is explicit.** For every task that depends on another system being in a particular state (secret in vault, DNS record, migration, dependency in manifest), add the prerequisite as its own earlier task.

6. **TDD steps predict their failing output.** Each "write the failing test" step names the expected red — exception type, assertion message, counts (`1 failed, 1 passed`). At execution, a prediction mismatch is a drift detector firing, not an inconvenience. Also: a known-failing test parked in "known risks" is a TODO, not TDD — if you can already write the failing test, the work belongs in this plan.

7. **Descope is explicit with reasons — at both scales.** Every plan has a "Descoped" section listing items considered and rejected, each with a named reason. Every change carries a "things we deliberately didn't do" list, because restraint that isn't written down will be undone by the next helpful editor.

## What to do when a check fails

Surface the specific gap to the user before proceeding to execution. Don't fix it silently — the gap is information about scope, not a cleanup task.

## Anti-patterns to flag

- "Handle edge cases" → which ones, doing what?
- "Add appropriate error handling" → appropriate to what?
- "Wire up the integration" → wire what to what, with which contract?
- "Similar to the existing X" → similar how? Copy-paste, extract, or new variant?
- "We can figure that out during implementation" → if you can't figure it out at plan time, you can't figure it out with broken code in your lap.
