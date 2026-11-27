---
name: recite-and-grill
description: Comprehension-check gate for intent transfer — the agent recites its model of what's being built, the human corrects it while corrections cost one sentence, then the agent grills back. Use at project inception (full), at milestone boundaries and major re-scopes (delta), or whenever the agent's picture of the product feels subtly off. NOT for feature-level work — the loop's explore + brainstorm steps cover that scale.
user-invocable: true
argument-hint: "[full | delta]"
---

# Recite and Grill

The rule this executes: `${CLAUDE_PLUGIN_ROOT}/playbooks/the-loop.md` — *"Make the agent tell you what it thinks you're building — then grill it."* The agent's model of the product is a guess until it's been recited and corrected out loud. The value proposition is not derivable from a type definition.

Honest scope: this skill structures the recitation and forces the inversion. The *catch* — hearing the wrong feature named as the heart and knowing it's wrong — is human judgment and stays with the human.

## Mode: full (project inception, or first contact with an existing project)

Recite, in your own words, without hedging, **committing to specifics** — a vague recitation defeats the instrument:

1. **The product in one sentence.** Not the feature list — the thing it is *for*.
2. **For whom.** The actual person, not "users."
3. **The heart.** Which single feature everything else exists to feed. (Case-study catch: the agent confidently named the daily persona voice; the heart was the long-view synthesis it fed. One sentence to correct at inception; a re-prioritized roadmap to correct at message 50.)
4. **Non-goals.** What this product deliberately is not, and won't become.
5. **The success metric — and what it smells like.** State the metric, then check it against the ethos: is it an engagement mechanic in disguise? (Case-study catch: "you use it daily, unbroken" proposed for a product whose ethos forbade streaks — *"a streak in a trenchcoat."*)
6. **The non-negotiables.** The load-bearing commitments, and what would violate each.
7. **Assumptions, ranked by confidence.** Lowest-confidence first — those are the grill targets.

The human corrects each item as it lands. Go a level deeper on anything corrected.

## Mode: delta (milestone boundary, re-scope, long gap since last session)

Recite only what moved:

1. **The new cycle's theme in one sentence**, and its shippable boundary.
2. **What changed about the product model** since the last recitation — scope, users, heart, constraints.
3. **What the last cycle's retro invalidated** — any assumption or rule now known wrong.
4. **The lowest-confidence assumption being carried into this cycle.**

If nothing moved, say so in two sentences and stop — a delta grill with no delta is ritual, not discipline.

## The inversion (both modes — do not skip)

Then reverse it: ask the human 3–5 targeted questions where your confidence is lowest. Not softballs — the questions whose answers would change the plan. "Anything you want to grill me on?" runs in both directions or it's a recital, not a grilling.

## Close-out

Persist every correction the moment it lands — CLAUDE.md for durable facts, memory for the rest (`memory-hygiene`). A correction that lives only in this conversation is a correction you'll pay for again.
