# Retro — Banking the Rigor — The One Where the Ledger Was Deaf in One Ear

*(Third in the July arc: the [second edition](2026-07-03-second-edition.md) wrote the book, the [complete environment](2026-07-03-complete-environment.md) made the install honest, and this one banked the strong-model judgment as artifacts — then watched the first two field tests find the first two real bugs.)*

## Mission

The window is closing. Fable time ends eventually and the practice moves back to Opus or GPT, so the mission was stated plainly: convert as much rented judgment as possible into owned artifacts — rules, checklists, examples, probes, hooks — before the lease is up. Then the mission grew a second act nobody scheduled: the product met its user, twice, and got bitten both times.

## What happened

The banking run went in one long push. The calibration playbook landed first — nine dials with directions for the downgrade day (step size becomes a ceiling, fan-out narrows, delegation drops from goals to steps) and one dial annotated *never loosens*, because evidence strictness is the fence, not the leash. Then run sheets under the judgment prose in `systematic-audit` and `diagnosis-lab`, three golden examples (a plan that passes all seven checks, a verification shown being done wrong and then right, and our own four-agents-one-pen dispatch as the topology case study), and two new hooks to keep the trust-boundaries sermon from preaching to an empty collection plate.

The secrets guard produced the arc's best involuntary moment: probing the freshly-installed hook, we fed it a fake `ghp_` token — *as a literal, in the probe command* — and the live guard blocked its own author mid-probe, reciting the exact lecture we'd written for it an hour earlier. Correct behavior, real bug in the doctor's probe (now assembles its token at runtime), and the strongest possible evidence the gate isn't a prop. The locksmith got arrested testing the lock. We framed it.

Then the grilling question turned into two skills after an honest argument — the user proposed two new *loops*, we pushed back that inception gates once per boundary rather than iterating, and `recite-and-grill` (full | delta) plus `cycle-inception` (project | milestone) shipped as gates, with the latch: no new cycle opens until the last one's retro exists. And to answer "how do we measure skill usage without counting by hand," a fourth hook: the usage ledger, one JSONL line per firing, feeding a new prune-what-never-fires pass.

Which is when the field tests began. **Test one:** the user ran the aggregation command and got a `FileNotFoundError` — not a bug in the hook (probed healthy under a sandboxed `HOME`) but a real design flaw: a missing ledger and a dead hook looked identical. Fix: the installer creates the ledger empty, making absence diagnostic — empty means *nothing fired yet*, missing means *the hook layer never installed*. **Test two:** the ledger stayed empty anyway, and this one drew blood. The evidence was sitting in our own transcript: when the user types `/groundskeeper-doctor`, the harness expands the skill directly — **no Skill tool call ever happens**. Model-initiated and user-initiated firings are disjoint paths, and our ledger listened on exactly one of them, undercounting user invocations by a clean 100%. Worse, the installer's idempotency check grepped for the script *name*, so it would have silently refused to register the same script under a second event, forever. Both fixed — dual-path capture with a `source` field, per-(script, event) registration — but the diagnosis stung precisely because it was our own chapter: the synthetic-payload tests verified the hook, and nothing verified that the harness *generates* those payloads on every path. Green tests, wrong claim. Theater with a test suite.

## By the numbers

- **18** playbooks (was 17); **17** skills (was 15); **4** hooks (was 1) across **5** (script, event) registrations
- **9** calibration dials; **1** that never loosens
- **3** golden examples; **36** hook test cases across the arc
- **6** commits, **2** field tests, **2** real bugs — both fixed within the hour, neither caught by any test we wrote
- **1** guard that arrested its own locksmith
- **100%** of user-invoked skills undercounted by ledger v1
- **0** lines in the ledger, still — and for the first time, correctly

## What we learned

- **Synthetic payloads verify the hook; only the wire verifies the harness.** We tested that the ledger handled payloads perfectly without ever checking the harness emits them on every firing path. Verify-the-wire applies to your own instrumentation exactly as hard as it applies to the product.
- **Field contact finds what construction probes can't.** Two uses by one user found two bugs that thirty-six test cases missed. Stick time isn't the phase after quality assurance — it *is* the quality assurance.
- **Make absence diagnostic.** A file that means "nothing yet" must look different from a file that means "the system is broken." Empty-vs-missing cost one line of installer and ended a whole class of confusion.
- **Idempotency keys are claims about shape.** "Is this script mentioned anywhere" was the wrong key the moment one script wanted two ears. Key on what can actually vary — (script, event) — not on what happened to be unique so far.
- **The gates you build apply to you first.** The secrets guard blocked its author; the verification nudge now watches the very sessions that wrote it. That's not irony — that's the product working.

## What's next

Stick time, now with instruments that have themselves been field-tested. The ledger's first real line arrives with the next fresh session; the eval harness (the transfer test: weaker model with the skill ≈ stronger model without) remains the biggest unbanked artifact while the window stays open. And the doctor deserves its scheduled spot on the audit calendar — it has now caught something real on every run but one.

The window is still closing. But the vault is filling up faster than the light is fading.
