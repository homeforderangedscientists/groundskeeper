# Plan Quality

**Companion skill:** `superpowers:writing-plans` covers *how* to write a plan. This playbook is the *rubric* for whether the plan you wrote is good enough to execute. See `prereqs.md`.

**Scope:** a written plan is for consequential work (the tiers are in `the-loop.md`). Routine work plans in a few lines of conversation; the rubric's checks on spec coverage, codebase match, and explicit descope still apply to those lines, at their size.

> A plan is a contract you write with future-you. Future-you will be context-deprived, possibly stressed, definitely without the reasoning you had during planning. The plan either carries that reasoning forward or it doesn't — and if it doesn't, future-you will fill the gaps with whatever seems plausible.

## Rules

### A plan with placeholders is a wish list
**Why:** "TODO: handle errors later" is the engineer outsourcing the hard part to future-them. Future-them will be confused, stressed, and without context. The hard part has to be done *at plan time*, not at implementation time.
**How to apply:** Every step contains the actual content. No "TBD," no "similar to above," no "implement later," no "add appropriate error handling." If you can't say what the error handling is, you're not ready to plan it yet — go back to brainstorming. A plan you can read and nod along to but couldn't execute yourself isn't specific enough. *Clause:* **a known-failing test deferred to "future work" is a TODO, not TDD** — if you can already write the failing test, the work belongs in this plan, not the next one.

### Size each step to its blame radius
**Why:** Bigger steps hide complexity. "Implement the feature" is a chapter, not a step. The goal is that when a step fails, you know exactly where — and that the executor can tell a real pass from a plausible one. Step *duration* was only ever a proxy for that, and the proxy is tier-dependent: a plan pre-chewed to five-minute steps for an executor that did not need it costs more to write and read than the work costs to do.
**How to apply:** One step is one verifiable outcome with a named check: the test that pins it, the command that proves it, the expected output. For a frontier-tier executor, that can be a whole self-contained unit (one module and its test file; one endpoint and its contract test). For a weaker or unfamiliar executor, hold the **2–5 minute hard ceiling** — "write the failing test" is a step, "run it and confirm the failure" is a step, "write the minimal implementation" is a step (`model-calibration.md`). At any tier, split a step when it has two independent ways to fail, when it crosses a system boundary, or when you cannot state its check in one line.

### The plan must cover the spec — and match the codebase
**Why:** A plan that drifts from the spec produces a feature that drifts from the requirement. Every section of the spec without a corresponding task is not a gap in the plan — it is a gap in the feature. And a plan can be wrong about the *codebase*, not just the spec: "create new test file" for a module that already has one (with a different mock convention), field names from the planning conversation that don't match the real schema.
**How to apply:** After writing the plan, walk every spec section and point at the task that implements it. If a section has no task, you have a hole — not a feature, a hole. Then walk the plan's *nouns* — every file it says to create, every field it names, every function it claims exists — and verify each against the tree (this is `the-loop.md`'s explore step cashing out). *Qualifier — cross-system ordering:* when a plan touches more than one system (code + infrastructure, code + migrations, code + secrets vault, code + DNS), the *order of operations* is part of the spec, even when the spec doesn't say so out loud. For every task, ask: "what must already be true in some other system before this task can run?" and add the prerequisite as its own earlier task.

### Predict the failing output before you run it
**Why:** "Write the failing test, see it fail" has a silent weakness: *any* failure looks like the expected failure if you never said what you expected. A test failing for the wrong reason (import error, fixture problem, different code path) reads as "step complete" and voids the red-green contract.
**How to apply:** For each TDD step, write the expected failure concretely into the plan — exception type, assertion message, counts (`1 failed, 1 passed`). At execution, compare actual to predicted before moving on. A mismatch is the drift detector firing: something unaccounted-for is happening, at the cheapest possible moment to find out. Case-study verdict after four consecutive prediction-matches: *"self-validating in a way no other discipline we've tried has been."*

### Descope explicitly. Name what's out, and name why
**Why:** A plan that only names what's *in* silently hopes everyone agrees on what's *out*. They won't. The items you silently omit will come back as surprise asks during implementation, as scope creep during review, or as "wait, I thought we were doing that" at the retro.
**How to apply:** In every plan, write a dedicated "Descoped" section. List every item the plan considered and decided not to do. Give each a named reason — "hardware-dependent, untestable in CI," "dependency too large for this release," "spec evolves faster than we can keep up," "low value for the complexity cost." A descope with a reason is a negotiable contract. A descope without a reason is an argument waiting to happen. *Clause:* the change-sized sibling is the **"things we deliberately didn't do" list** — the considered-and-declined edits, each with its reason. The reason is what stops a future session (or me) from "helpfully" making the change; restraint that isn't written down will be undone by the next helpful editor.

## Plan template

```md
# Plan: [one-line description]

## Goal
[1-2 sentences: what this achieves, why it matters, what "done" looks like.]

## Spec coverage
[Walk the spec. Each requirement → which step satisfies it.]
- Requirement A → Step 3
- Requirement B → Step 5, Step 7
- Requirement C → Step 1 (prerequisite)

## Steps
1. [One verifiable outcome] — the actual command/test/file, the check that proves it, and for TDD steps the predicted failing output
2. [One verifiable outcome]
3. ...

## Cross-system order-of-operations
[If the plan touches more than one system, the prerequisites in each system, in order.]
- Before Step 5: set SECRET in vault
- Before Step 7: DNS entry for new domain exists
- Before deploy: migration M123 has run

## Descoped (with reasons)
- [Thing not in this plan] — [reason it's out]
- [Another thing not in this plan] — [reason it's out]

## Deliberately not doing (adjacent edits considered and declined)
- [Edit we could have made] — [why not]

## Verification
[How you'll prove the feature works at the end. Commands, expected outputs, environment.]
```

## Anti-patterns

- **"Handle edge cases"** — which edge cases? What do they do?
- **"Add appropriate error handling"** — appropriate to what?
- **"Wire up the integration"** — wire what to what, with which contract?
- **"Similar to the existing X"** — similar how? Copy-paste? Extract and share? New variant?
- **"We can figure that out during implementation"** — if you can't figure it out at plan time, you definitely can't figure it out when you're elbow-deep in broken code.

## Pins

- *If you can't fill in the step right now, you can't implement it right now.*
- *One step, one check. If you can't name the check in a line, split the step.*
- *Walk every spec section and name the task that implements it. Walk the plan's nouns against the tree.*
- *An unpredicted failure proves nothing. Say what red you expect, then check you got that red.*
- *Every plan has a descoped section. Every descoped item has a reason.*
- *Restraint that isn't written down will be undone by the next helpful editor.*
- *When a task assumes another system is in a particular state, the assumption is part of the spec — and the step that gets the system into that state is part of the plan.*

## See also

- `the-loop.md` — where planning sits in the cycle (after brainstorm, before TDD)
- `verification.md` — the verification section is where the plan cashes in
- `parallel-agents.md` — the file map is the plan for parallel work
