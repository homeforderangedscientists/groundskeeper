# Diagnosis — Build the Lab

> Debugging as a discipline with equipment, not a recovery mode. The scarce resource in a debugging session isn't fixes — I can generate plausible fixes indefinitely — it's *evidence*. These rules are how evidence gets manufactured and read.

## Rules

### Build the diagnostic surface before the fix
**Why:** Without observability you debug by re-reasoning about source, and I am dangerously good at that: confident, plausible, unverifiable. For state-dependent bugs, hand-reproduction pollutes the state, and re-running today's code tells you what today's code does — not what last week's did.
**How to apply:** When a bug class recurs, stop fixing instances. Ship the instrument first: persist the decision trace at decision time (not reconstructed later), build a replay playground, make diagnostics exportable so a bug report carries its own evidence. Then fix the backlog — it falls in batches. Case-study result: the release that shipped a trace column *instead of* a fix enabled closing four real misfires "in a single afternoon" two releases later.

### The ticket's diagnosis is a hypothesis. Read the trace before believing the issue
**Why:** Bug reports arrive with a diagnosis baked into the framing — including tickets you filed, including tickets I filed — and the framing is wrong often enough to be the most expensive thing to trust. Case study: a whole hedge-suppression subsystem was drafted before the trace showed the real cause was one missing word in a keyword list. *"A beautiful fix for a problem that didn't exist."*
**How to apply:** Before designing any fix, pull the actual evidence for the actual failing case — the persisted trace, the raw payload, the log line at failure time — and check the ticket's story against it. No trace to pull? You're in the rule above: build the instrument first.

### A fixed bug's class is a search query, not a closed ticket
**Why:** Bugs come in families; the siblings are one layer up or down. One case study found the *same* failure mode ("public path silently broken, masked by the web client") three separate times in three layers — nginx map, perimeter middleware, API-key exemptions — three full diagnoses that could have been one diagnosis and two greps.
**How to apply:** After confirming a fix, turn the root cause into a search: where else does this pattern appear, which layer does the same job, what else is masked by the same client? Ten minutes. Run the same probe one layer deeper. File what you find.

### Exploration mode is not production mode
**Why:** Stateful rules that are correct in the real flow (fairness rotation, cooldowns, caches) misbehave against a playground's frozen state — and it looks exactly like a production bug. Case study: a "never-seen-recently wins" rotation rule, correct in production, gave one figure a 100% monopoly in the debug playground, where history never updates.
**How to apply:** When a bug reproduces only in the diagnostic surface, ask which production invariants assume state that *moves*. If the playground freezes that state, fix the playground — an explicit bypass flag it passes and production doesn't. Production ships byte-identical.

### When the runner wedges, suspect the runner
**Why:** Test runners, bundlers, caches, and sandboxes have their own failure modes, and I will happily generate code-level explanations for all of them. Failures in files you didn't touch, at speeds that make no sense, are the tooling talking.
**How to apply:** Flip the hypothesis early: different pool mode, clear the tool's cache, retry the build. If a configuration works, adopt it, note the mystery, move on — investigation depth follows blast radius (see `trust-boundaries.md`). Catalog: vitest hang → `--pool=forks`, 250 tests in 1.5s; 38 unrelated hangs → `rm -rf node_modules/.vitest` after parallel agents corrupted the cache; one red `npm install` → retry. *Some reds are just the registry having a moment.*

## Pins

- *When the same bug class bites twice, the next thing you ship is the instrument, not the fix.*
- *The ticket tells you where it hurts. Only the trace tells you what's broken.*
- *After every fix, hunt the siblings one layer deeper. The class dies by search, not by ticket.*
- *When the bug only reproduces in the lab, suspect the lab's frozen state.*
- *Failures in files you didn't touch, at speeds that don't make sense, are the runner talking.*

## See also

- `verification.md` — evidence discipline; "when the second fix fails the same way, stop fixing and start diagnosing"
- `failure-modes.md` — "loops on the same wrong fix" is this playbook's trigger
- `the-loop.md` — the explore step is this discipline at plan scale
