# Model Calibration — The Downgrade Checklist

> `models-and-harnesses.md` establishes that the disciplines are model-invariant and only the calibration moves. This playbook is the calibration: which dials, which direction, when the model tier drops. Written while a frontier-tier model was still in the room, for the day it isn't.

**Load when:** switching to a weaker or unfamiliar model tier, moving to a non-Claude model (GPT, GLM, Qwen), returning to a project last touched by a stronger model, or when a familiar model starts failing in unfamiliar ways after a provider-side update.

## What a stronger model was doing for you invisibly

A frontier model self-supplies judgment under ambiguity, long-horizon coherence, and the instinct to verify its own claims. None of those transfer with the config. When the tier drops, the artifacts must carry what the model no longer does — that's what these dials adjust. The inverse warning also holds: *a weaker model fails more often but less convincingly.* Its failures are easier to catch; the danger zone is mid-tier output that's wrong at frontier confidence.

## The dials

| Dial | Frontier tier | Weaker / unfamiliar tier | Why it moves |
|---|---|---|---|
| **Plan step size** | 2–5 min guideline; architecture can relax it | 2–5 min **hard ceiling**; split anything longer | Bigger steps hide more failure when the executor can't self-detect drift |
| **Fan-out width** | 4+ parallel agents; automated gates audit | **≤ 2** agents; human reads every merge; wave pattern mandatory, not situational | Weaker models are worse orchestrators *and* worse subagents — errors compound at both ends |
| **Context bootstrap** | Hand over load-bearing files; model skims well | Fewer files, more curation; state the answer's location, don't make it hunt | The same context a strong model skims, a weak one drowns in |
| **Ambiguity handling** | Model asks or flags gaps by instinct | Add explicit standing rule: **"if a fact is missing, ask — never infer"**; expect to answer more questions | Gap-filling with confident fiction is the first behavior to return |
| **Session length** | Long sessions hold; context summarization survives | Shorter cycles; externalize state to files (plan, TODO, memory) **every few turns**; treat every session as about to end | Long-horizon coherence degrades before anything else |
| **Delegation altitude** | Delegate goals; model decomposes | Delegate steps; you decompose. Skills must be checklists with exact commands, not principles | "Judgment-shaped" instructions assume the reader supplies the rigor |
| **Correction cadence** | Message-2 rule | Message-2 rule, **enforced harder** — and expect to re-state corrections; promote to skill/hook at the *second* occurrence, not the third | Instruction retention across turns drops with tier |
| **Trust in self-reports** | Low (evidence required) | **Zero.** Every claim needs the pasted command output; run spot-check re-verifications yourself | "Sounding done" diverges further from "being done" |
| **Evidence strictness** | Evidence before assertions | **Unchanged. This dial never loosens.** | The gate is the discipline; loosen it and nothing downstream holds |

## What never moves

The loop (explore → brainstorm → plan → TDD → verify → commit → retro), evidence-before-assertions, blast-radius confirmation, secrets hygiene, retros at cycle close. A weaker model needs these *more*, not less — the dials above change how tightly you hold the leash, never whether the fence exists.

## Trust shifts from the model to the gates

The single structural move on downgrade: whatever rigor the model was supplying, relocate into layers that don't degrade —

1. **Hooks** don't get tired, don't lose context, and comply at every tier. Anything that was "the model reliably remembers to X" becomes a hook candidate on day one of the downgrade.
2. **CI gates** carry more review weight. If gates were advisory at frontier tier, make them blocking now.
3. **Checklists inside skills** are the prompt-layer shadow of hooks — they survive harness swaps that hooks don't (see `models-and-harnesses.md`).
4. **Golden examples** beat principles. A weaker model pattern-matches a worked example (`skills/*/examples/`) better than it derives from seven rules. When output shape is wrong, show a passing example before rewriting the instructions.

## Mixed-tier work

Pick the tier by the shape of the work (`models-and-harnesses.md`), and route deliberately when both tiers are available: mechanics, refactors, and gated work go cheap; synthesis, taste, audit *reading*, and anything ambiguity-shaped goes to the strongest available model. If the strong tier is temporary, spend it authoring artifacts the weak tier will execute — skills, hooks, probes, evals, design docs — not on work the weak tier could gate-check its own way through.

## The re-check

After two weeks on a new tier, retro against this table: which dials did you actually need to move that this playbook didn't name? Add them. This playbook was calibrated against one downgrade; it improves the way everything here improves — by the next one writing down what surprised it.

## See also

- `models-and-harnesses.md` — the layer mapping and tier-by-shape-of-work rule this playbook extends
- `memory-and-skills.md` — promotion thresholds (which tighten on downgrade)
- `parallel-agents.md` — fan-out rules (which narrow on downgrade)
- `failure-modes.md` — the shapes return faster at lower tiers; same fixes apply
