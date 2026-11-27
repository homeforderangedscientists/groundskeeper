# Model Calibration — Both Directions

> `models-and-harnesses.md` splits the rules into two kinds: evidence rules, which never move, and pacing rules, which are calibration. This playbook is the calibration: which dials, which direction, when the model tier drops *or rises*. The first edition only tightened. A checklist that only tightens is a ratchet, and a ratchet turns every past model's weakness into a permanent tax on the next one.

**Load when:** switching model tier in either direction, moving to another vendor's model, returning to a project last touched by a different tier, a vendor ships a new generation, or a familiar model starts failing in unfamiliar ways after a provider-side update.

## Two kinds of rule

| Kind | What it protects against | Moves with tier? | Examples |
|---|---|---|---|
| **Evidence rules** | A structural property of the partnership: prose is not proof, written context is not a witness, some actions cannot be undone | **Never** | Evidence before assertions, the revert question, probe the gate, blast-radius confirmation, secrets hygiene, retros at cycle close |
| **Pacing rules** | A capability gap in the model doing the work | **Yes, both ways** | Plan step size, brainstorm-before-everything, plan-before-first-edit, fan-out width, session length, delegation altitude |

The test for which kind a rule is: *would a perfect executor still need it?* A perfect executor still cannot prove a deploy by saying so, so evidence stays. A perfect executor does not need its work pre-chewed into five-minute steps, so step size is pacing.

## What a stronger model was doing for you invisibly

A frontier model self-supplies judgment under ambiguity, long-horizon coherence, and the instinct to verify its own claims. None of those transfer with the config. When the tier drops, the artifacts must carry what the model no longer does. The inverse warning also holds: *a weaker model fails more often but less convincingly.* Its failures are easier to catch; the danger zone is mid-tier output that is wrong at frontier confidence.

## The dials

| Dial | Frontier tier | Weaker / unfamiliar tier | Why it moves |
|---|---|---|---|
| **Process weight** | Scales with risk (the three tiers in `the-loop.md`); routine work skips the brainstorm and the written plan, out loud | Full loop for anything non-trivial | Ceremony substitutes for judgment the model no longer supplies |
| **Plan step size** | Steps sized to blame radius; a step can be an hour if one test file pins it | 2–5 min **hard ceiling**; split anything longer | Bigger steps hide more failure when the executor cannot self-detect drift |
| **Fan-out width** | 4+ parallel agents; automated gates audit | **≤ 2** agents; human reads every merge; wave pattern mandatory | Weaker models are worse orchestrators *and* worse subagents |
| **Context bootstrap** | Hand over load-bearing files; model explores the rest itself | Fewer files, more curation; state where the answer is | The context a strong model skims, a weak one drowns in |
| **Ambiguity handling** | Model asks or flags gaps by instinct | Standing rule: **"if a fact is missing, ask — never infer"** | Gap-filling with confident fiction is the first behavior to return |
| **Session length** | Long sessions hold; summarization survives | Shorter cycles; externalize state to files every few turns | Long-horizon coherence degrades before anything else |
| **Delegation altitude** | Delegate goals; model decomposes | Delegate steps; you decompose. Skills are checklists with exact commands | "Judgment-shaped" instructions assume the reader supplies the rigor |
| **Instruction register** | Plain statements with the reason attached; emphasis is noise and causes over-application | Explicit, repeated, checklist-shaped | A model that follows instructions precisely follows a shouted one past the point where it applies |
| **Correction cadence** | Message-2 rule; promote at the third occurrence | Message-2 rule, enforced harder; promote at the **second** | Instruction retention across turns drops with tier |
| **Reasoning effort** | Set per role: high for planning and review, medium or low for mechanical execution | High everywhere it is offered | Effort is a second axis beside model choice; a cheap model at high effort is not a strong model |
| **Trust in self-reports** | Low (evidence required) | **Zero.** Spot-check re-verifications yourself | "Sounding done" diverges further from "being done" |
| **Evidence strictness** | Evidence before assertions | **Unchanged. This dial never moves.** | The gate is the discipline; loosen it and nothing downstream holds |

## The downgrade move: trust shifts from the model to the gates

Whatever rigor the model was supplying, relocate into layers that do not degrade:

1. **Hooks** do not get tired, do not lose context, and comply at every tier. Anything that was "the model reliably remembers to X" becomes a hook candidate on day one.
2. **CI gates** carry more review weight. If gates were advisory at frontier tier, make them blocking.
3. **Checklists inside skills** are the prompt-layer shadow of hooks — they survive harness swaps that hooks do not.
4. **Golden examples** beat principles. A weaker model pattern-matches a worked example (`skills/*/examples/`) better than it derives from seven rules.

## The upgrade move: retire scaffolding on evidence, not on mood

A stronger model makes some scaffolding pure cost: tokens, latency, and a habit of ritual that teaches everyone the gates are theater. Retiring it is correct. Retiring it because the new model *feels* better is the honeymoon. The difference is a measurement.

Run this at every model-generation change, and whenever the main session's model changes:

1. **Re-point the roles, and re-check what each tier name means now.** Vendors reuse names across generations with a different rank (a name that was the flagship in one generation was the everyday tier in the next). Read the vendor's current catalog; never bump a version number in place. Then run `groundskeeper-doctor`.
2. **Re-derive the seat.** If the model in the main chair is now the planner tier, the two-model loop stops dispatching a planner (see the `two-model-loop` skill).
3. **List the pacing rules currently in force** — step ceilings, mandatory brainstorms, plan-first dispatch, fan-out caps, forced checkpoints. Each is a hypothesis that the model still needs it.
4. **Test each with the revert question, applied to the rule.** Would the output differ with the rule removed? Run the skill evals with and without (`evals/`, via `claude plugin eval`, which adds a no-plugin baseline arm), or run one real task each way and compare the diffs. No measurable difference *on a case that actually exercises the rule* means the rule is dead weight at this tier: move it to the weaker-tier column, do not delete it. The next downgrade will want it back. No difference on a case that never needed the rule means only that the case is too easy — write a harder one before concluding anything.
5. **Soften the register.** Rewrite instructions that shout. Current models over-apply emphasized rules.
6. **Leave every evidence rule exactly where it is.** If step 4 tempts you to relax one, re-read the table at the top: a better model fails less often and more convincingly.
7. **Write down what you retired and why**, in the retro. A relaxation nobody recorded is indistinguishable from drift.

## Mixed-tier work

Pick the tier by the shape of the work (`models-and-harnesses.md`) and route deliberately when several tiers are available: mechanics, refactors, and gated work go cheap; synthesis, taste, audit *reading*, and anything ambiguity-shaped goes to the strongest available model. If the strong tier is temporary, spend it authoring artifacts the weak tier will execute — skills, hooks, probes, evals, design docs — not on work the weak tier could gate-check its own way through.

## The re-check

After two weeks on a new tier, in either direction, retro against the dials table: which did you actually need to move that this playbook did not name? Add them. This playbook was calibrated against one downgrade and one upgrade; it improves the way everything here improves — by the next one writing down what surprised it.

## See also

- `models-and-harnesses.md` — the layer mapping and the tier-by-shape-of-work rule
- `the-loop.md` — the three risk tiers that process weight scales with
- `memory-and-skills.md` — promotion thresholds, and measuring whether a skill earns its place
- `parallel-agents.md` — fan-out rules
- `failure-modes.md` — the shapes return faster at lower tiers; same fixes apply
