# The Loop

**Prereq skills:** `superpowers:brainstorming`, `superpowers:writing-plans`, `superpowers:test-driven-development`, `superpowers:verification-before-completion`. Those skills execute the individual steps. This playbook is about *how the loop fits together*: first-conversation discipline, pacing, drift correction, and cycle nesting. See `prereqs.md`.

> The core development cycle — **explore → brainstorm → plan → TDD → verify → commit → retro** — plus first-conversation discipline. Every rule in the other playbooks hangs off this.

## First conversation

### Bootstrap with the smallest context that contains the answer
**Why:** Dumping the whole repo into the window dilutes the signal. Token budget is attention budget.
**How to apply:** Hand me the load-bearing files — CLAUDE.md or the relevant doc, the file you're editing, the test that pins its behavior. Let me pull more if I ask. Don't preload "just in case."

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

### Explore before you plan. The plan is not the codebase
**Why:** Plans are written from a *picture* of the codebase, and the picture is stale — features quietly shipped, test files that already exist with their own conventions, schema fields named differently than the ticket remembers. Case-study numbers: three commands (a grep, a migration-state check, an `ls`) took ten minutes and collapsed a twenty-task plan to five, because five acceptance criteria had already shipped. Exploration also finds the bugs nobody filed — a survey agent's aside ("nginx blocks social crawlers by default") exposed three releases of silently broken share previews. *The silence is the symptom.*
**How to apply:** Before any plan: run the cheap reads (grep the feature, list the directory, check migrations, open the schema). For release-scale work, dispatch a survey agent to read the surface and report what's actually there. If exploration contradicts the spec, the exploration wins — update the spec.

### Run the whole loop. Skip a step out loud or pay for it silently
**Why:** Each step catches a different class of failure that the others can't: a stale picture of the codebase, scope drift, missing files, wrong implementation, "tests green / feature broken," irreversibility, and the mistake you're about to repeat.
**How to apply:** Run all seven for every non-trivial task. Each step has its own superpowers skill that enforces the discipline — load the one you need at that step. If you skip a step, say which and why. "I'm skipping TDD because this is a doc-only change" is fine. Silently skipping is how you get surprise regressions on Thursday.

### Brainstorm before planning. Plan before code
**Why:** A plan written from a vague idea is a wish list. Code written from a vague plan is a mess you rewrite. Out of order, the bounds are hallucinated.
**How to apply:** Even for a one-day task, brainstorm first (`superpowers:brainstorming` sets the discipline). Then plan (`superpowers:writing-plans` + the `plan-quality.md` rubric). Then code. *Qualifier:* the brainstorm amortizes across cycles when the work is repetitive and the upfront thinking was rigorous (e.g., a single PRD feeding ten releases). The test: are the current cycle's decisions pinned by the earlier brainstorm, or being reinvented each release? If reinventing, the brainstorm is stale; redo it.

### Frequent commits are not optional
**Why:** Agents introduce subtle bugs across many files at once. Bisecting only works if commits are small enough to bisect against. One giant commit is an unbisectable wall.
**How to apply:** One logical change, one commit. If you can't summarize the diff in one sentence, split it. *Precondition:* the pipeline must be fast enough to support this cadence. If CI takes 40 minutes per push, the rule inverts — batch changes, fix the pipeline first. See `pipeline-foundation.md`.

### Retros feed the next loop
**Why:** The lesson learned in retro N becomes the rule applied in loop N+1. Without retros, the loop forgets — and a loop with no memory is a hamster wheel that compiles.
**How to apply:** A retro is mandatory at the end of every release, even small ones. An honest paragraph beats a dishonest page. See `retros.md` for the full discipline.

### Cycles nest. Each level needs a theme, a boundary, and all three phases
**Why:** A loop at the wrong scale is either too small to ship anything meaningful or too big to retro honestly. Cycles without themes get named by date and forgotten.
**How to apply:** The task-level loop is the six steps as written. The release-level loop is the same shape on a larger canvas: a themed slice of the roadmap, an upfront plan (often a file map for parallel work), execution (often in waves), validation in the environment that matters, and a retro written in voice with a nickname. The project level is the same again: a PRD that sets the arc, a roadmap, a final retro. Each level needs a name you could say in one sentence and a boundary someone outside the work would recognize as shippable. The opening phase at the two upper altitudes is a checklist, not a vibe — the `cycle-inception` skill (`project` | `milestone`) runs it, including the latch: no new cycle opens until the last one's retro exists.

## See also

- `diagnosis.md` — the explore step at bug scale: read the trace before believing the issue
- `plan-quality.md` — what makes a plan executable
- `verification.md` — the "verify" step
- `retros.md` — the "retro" step (load-bearing)
- `memory-and-skills.md` — what to do with a correction that keeps coming up
