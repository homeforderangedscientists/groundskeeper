# The Loop

**Companion skills:** `superpowers:brainstorming`, `superpowers:writing-plans`, `superpowers:test-driven-development`, `superpowers:verification-before-completion` execute individual steps when a step is being run at full weight. This playbook is about *how the loop fits together*: first-conversation discipline, how much of the loop a task earns, drift correction, and cycle nesting. See `prereqs.md`.

> The core development cycle — **explore → brainstorm → plan → TDD → verify → commit → retro** — plus first-conversation discipline. Every rule in the other playbooks hangs off this.

**Who this is written to.** These playbooks are in the agent's voice, addressed to the engineer ("hand me the load-bearing files"). An agent reading them applies the first-person statements to itself and treats rules about the engineer's conduct ("correct drift in message 2") as context for what the engineer will do — not as instructions to carry out.

## First conversation

### Bootstrap with the smallest context that contains the answer
**Why:** Dumping the whole repo into the window dilutes the signal. Token budget is attention budget.
**How to apply:** Hand me the load-bearing files — CLAUDE.md or the relevant doc, the file you're editing, the test that pins its behavior. Let me pull more if I ask. Don't preload "just in case." *Direction:* this is a rule about what the engineer pastes in. It is not a limit on what the agent reads — exploration (below) is the agent pulling context on purpose, and it should read as widely as the task needs.

### Correct drift in message 2, not message 50
**Why:** Corrections early are nearly free. Corrections late mean rewriting ten turns built on top of the drift.
**How to apply:** The moment I do something you don't want — naming, tone, pattern, where I put the file — stop and say so. Then ask whether the correction should become a memory entry so the next conversation starts already corrected. *Sharpening:* the highest-leverage corrections are **conceptual reframings**, not code corrections — "this should be an anticipation register, not a bright-day register" saved a case-study release for the cost of one sentence. Correct the frame now, or the code one release later.

### Make the agent tell you what it thinks you're building — then grill it
**Why:** I will otherwise carry a confident, plausible, subtly wrong picture of what the project is *for*, and every plan I write optimizes toward it. You cannot derive the value proposition from a type definition. A case-study elicitation session caught me naming the wrong feature as the product's heart, and proposing a success metric that was the exact engagement mechanic the product forbids ("a streak in a trenchcoat") — both for the cost of one sentence each.
**How to apply:** Before architecture, at project start and at every major re-scope: ask "do you fully understand what we are building?", make me answer in my own words at increasing depth, correct what comes back, then invert it ("anything you want to grill me on?"). Persist the decisions the moment they land. The `recite-and-grill` skill hosts this move (full at inception, delta at re-scopes); it structures the recitation — the catch stays human.

### If the agent doesn't know something, tell it. Don't let it guess
**Why:** Hallucination is most likely when I'm confidently filling a gap. "It should know that" is the engineer's fault, not mine — I only know what's in the window.
**How to apply:** Any time you catch yourself thinking "well it should know" — stop and write it down. Feed it in. Then put it in CLAUDE.md or memory so the next session starts with it.

## The loop (seven steps)

Explore → Brainstorm → Plan → TDD → Verify → Commit → Retro. Each step catches a class of failure the others can't. Skip a step out loud or pay for it silently.

### Weight the loop by risk, not by habit
**Why:** The seven steps are two kinds of thing. Explore, verify, and retro are *evidence* steps: they find out what is true, and no model outgrows them. Brainstorm, the written plan, and step-by-step TDD ordering are *pacing* steps: they pre-chew the work, and how much pre-chewing a task needs depends on the task's risk and the model doing it (`model-calibration.md`). Running full ceremony on a contained change costs more than the change, and ritual that visibly isn't needed teaches everyone that the gates are theater — which is how the gates stop being run on the day they matter.
**How to apply:** Size the task before starting, say which tier it is, and run that tier's loop.

| Tier | What it looks like | What runs |
|---|---|---|
| **Trivial** | Typo, one-line config, a comment, a doc fix | Make the change, verify it, commit |
| **Routine** | Contained and reversible; one system; requirements clear; existing tests or gates cover the area | Explore → implement with tests → verify → commit. The plan is a few lines in the conversation, not a document. No brainstorm |
| **Consequential** | Any of: crosses a system boundary, hard to reverse, ambiguous requirements, new architecture or shared interface, parallel fan-out, security or data-loss surface, more than a day of work | All seven steps. Written plan through the `plan-quality.md` rubric. Independent review before done (`two-model-loop` skill) |

Explore and verify run at every tier; only their size changes. When in doubt between two tiers, the test is recovery time if the change is wrong (`trust-boundaries.md`): seconds means the lower tier, someone else's afternoon means the higher. A task that turns out bigger than its tier gets re-tiered out loud, mid-flight. *Tier qualifier:* on a weaker or unfamiliar model, treat Routine as Consequential.

### Explore before you plan. The plan is not the codebase
**Why:** Plans are written from a *picture* of the codebase, and the picture is stale — features quietly shipped, test files that already exist with their own conventions, schema fields named differently than the ticket remembers. Case-study numbers: three commands (a grep, a migration-state check, an `ls`) took ten minutes and collapsed a twenty-task plan to five, because five acceptance criteria had already shipped. Exploration also finds the bugs nobody filed — a survey agent's aside ("nginx blocks social crawlers by default") exposed three releases of silently broken share previews. *The silence is the symptom.*
**How to apply:** Before any plan: run the cheap reads (grep the feature, list the directory, check migrations, open the schema). For release-scale work, dispatch a survey agent to read the surface and report what's actually there. If exploration contradicts the spec, the exploration wins — update the spec.

### Run the whole loop for consequential work. Skip a step out loud or pay for it silently
**Why:** Each step catches a different class of failure that the others can't: a stale picture of the codebase, scope drift, missing files, wrong implementation, "tests green / feature broken," irreversibility, and the mistake you're about to repeat.
**How to apply:** Run all seven for consequential work. The superpowers skills execute individual steps at full weight — load the one you need at that step. Whatever the tier, if you skip a step, say which and why. "Routine tier: no brainstorm, plan is the three lines above" is fine. Silently skipping is how you get surprise regressions on Thursday.

### Brainstorm before planning. Plan before code
**Why:** A plan written from a vague idea is a wish list. Code written from a vague plan is a mess you rewrite. Out of order, the bounds are hallucinated.
**How to apply:** For consequential work, brainstorm first (`superpowers:brainstorming` sets the discipline). Then plan (`superpowers:writing-plans` + the `plan-quality.md` rubric). Then code. The order holds at every tier even when a step shrinks to a sentence: know what you are building before deciding how, and decide how before typing. *Qualifier:* the brainstorm amortizes across cycles when the work is repetitive and the upfront thinking was rigorous (e.g., a single PRD feeding ten releases). The test: are the current cycle's decisions pinned by the earlier brainstorm, or being reinvented each release? If reinventing, the brainstorm is stale; redo it.

### Frequent commits are not optional
**Why:** Agents introduce subtle bugs across many files at once. Bisecting only works if commits are small enough to bisect against. One giant commit is an unbisectable wall.
**How to apply:** One logical change, one commit. If you can't summarize the diff in one sentence, split it. *Precondition:* the pipeline must be fast enough to support this cadence. If CI takes 40 minutes per push, the rule inverts — batch changes, fix the pipeline first. See `pipeline-foundation.md`.

### Retros feed the next loop
**Why:** The lesson learned in retro N becomes the rule applied in loop N+1. Without retros, the loop forgets — and a loop with no memory is a hamster wheel that compiles.
**How to apply:** A retro is mandatory at the end of every release, even small ones. An honest paragraph beats a dishonest page. See `retros.md` for the full discipline.

### Cycles nest. Each level needs a theme, a boundary, and all three phases
**Why:** A loop at the wrong scale is either too small to ship anything meaningful or too big to retro honestly. Cycles without themes get named by date and forgotten.
**How to apply:** The task-level loop is the seven steps as written, weighted by tier. The release-level loop is the same shape on a larger canvas: a themed slice of the roadmap, an upfront plan (often a file map for parallel work), execution (often in waves), validation in the environment that matters, and a retro written in voice with a nickname. The project level is the same again: a PRD that sets the arc, a roadmap, a final retro. Each level needs a name you could say in one sentence and a boundary someone outside the work would recognize as shippable. The opening phase at the two upper altitudes is a checklist, not a vibe — the `cycle-inception` skill (`project` | `milestone`) runs it, including the latch: no new cycle opens until the last one's retro exists.

## See also

- `diagnosis.md` — the explore step at bug scale: read the trace before believing the issue
- `model-calibration.md` — how the tiers shift when the model does
- `plan-quality.md` — what makes a plan executable
- `verification.md` — the "verify" step
- `retros.md` — the "retro" step (load-bearing)
- `memory-and-skills.md` — what to do with a correction that keeps coming up
