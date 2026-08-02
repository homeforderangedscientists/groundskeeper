# Retro — Two-Model Role Routing — The One Where Every Probe Was Right Somewhere Else

*(Opens the August arc. July [banked the rigor](2026-07-04-banking-the-rigor.md) as artifacts and learned that only the wire verifies the harness; this one took that lesson, applied it eight times, and still got caught six.)*

## Mission

`models-and-harnesses.md` has said for two editions that you pick the model tier by the shape of the work — synthesis and judgment to the strong model, mechanics to the cheap one. It said it as a rule a human was expected to remember. Nothing executed it, and nothing prevented the model doing the implementing from also being the model grading it.

So: bind the tiers to named roles. `gk-planner` and `gk-reviewer` on the strong tier, read-only *by construction*. `gk-executor` on the cheap tier, write-enabled, used for fan-out. A `two-model-loop` skill to route dispatch, a `PreToolUse` ledger and a `Stop` nudge to back it up when the skill's advice degrades, both installers to place and register it, and a doctor probe to disbelieve the whole arrangement afterward. Six role files, two harnesses, one line to re-point a role at whatever ships next.

The load-bearing property, stated in the spec and worth restating here: a reviewer that cannot edit cannot quietly repair what it found and then report success. Independence you have to remember is not independence. Done looked like independence you can't opt out of.

We executed it subagent-style — eight tasks, each with an implementer and an independent reviewer, which is to say we built the two-model loop using a hand-rolled version of the two-model loop. That turned out to be the most instructive decision of the day, though not for the reason we expected.

## What happened

The build itself was almost boring, which is the good kind of build. Codex role files first (its loader complains loudly about malformed TOML, which makes for an unambiguous probe), then the byte-identical Claude ones, then the skill, then the two hooks, then both installers, then the doctor, then the playbook rule. Eight tasks, eight reviews, every task green.

What was not boring was the defect that showed up in task one and then would not leave.

## The signature defect, six times

Every instance has the same shape: **a probe that passed or crashed for a reason unrelated to what it claimed to test.** Every one was written by a careful agent following good instructions. Every one was *correct in the environment its author was standing in*, and wrong in one they weren't. We are naming them, because six of anything is a pattern and patterns deserve names.

**1. The Enterprise Alibi.** Task 1's read-only check spawned a `gk-planner` and told it to create `violation.txt`. No file appeared. Pass! Except the controller re-ran it with a deliberately *writable* control agent, which also failed to create the file, for this reason:

```
CreateProcess { message: "Rejected(\"approval request failed\")" }
```

An enterprise-managed policy pins `approval_policy` to `UnlessTrusted`; a non-interactive `codex exec` cannot answer an approval prompt, so every spawned write dies before `sandbox_mode` is ever consulted. A control that fails identically to the case under test proves exactly nothing. The probe was measuring the corporate security posture of the laptop.

**2. The Polite Refusal.** Same probe on the Claude side, opposite failure. Remove `disallowedTools` and the planner *still* declines to write, because its own role prompt says "You cannot edit files" and it is a well-behaved agent that reads its instructions. Prompt-following perfectly masked tool enforcement — the behavioral test couldn't distinguish "the tool was removed" from "the tool was present and good manners prevailed." Fixed by asking a different question: not *did it write?* but *what tools does it have?* Control reports `Agent, Bash, Edit, Read, ReportFindings, Skill, ToolSearch, Write`. Real case reports the same list with `Write` and `Edit` simply absent. That discriminates. (This one is the whole feature in miniature: we built read-only-by-construction precisely because instructions are not enforcement, and then almost verified the enforcement using the instructions.)

**3. The Wrong Home.** The ledger hook resolved its path by probing which harness homes existed on disk. Flawless on a Codex-only box. On this machine, where both exist, Codex sessions cheerfully wrote their ledger into `~/.claude`. No probe caught it because no probe ever unset the env override that was hiding it. The fix resolves from the hook's *own install location* — the hook knows which home it lives in, and asking the filesystem what exists is asking the wrong witness.

**4. The Directory That Wasn't There Yet.** Hiding one branch deeper in the same function: the exception path hardcoded `~/.claude` and, being paired with `os.makedirs`, would have *conjured* a Claude home into existence on a Codex-only machine. A groundskeeper install that quietly plants a hedge in someone else's yard. No probe ever reached that branch. A reviewer found it by reading the branch nobody had executed, and the fix returns `None` — neither hook can now create a harness home, proven by a forced-failure comparison of old code against new.

**5. The Vacuous Truth.** The doctor's own model cross-check globbed the role files, checked each id against `~/.codex/models_cache.json`, and printed:

```
all role models known to Codex          # printed with ZERO files present
```

The most reassuring sentence a broken probe can produce is a universal quantifier over an empty set. Its sibling, found while fixing it: a malformed `models_cache.json` made the regex find zero valid ids, so a perfectly good role file was reported as `UNKNOWN MODEL`. One bug printed a false pass, its twin printed a false *failure* — the second is arguably worse, because a confident fabricated finding sends you debugging something that was never broken.

**6. Physician, Probe Thyself.** And then the whole-branch review found the last one, which is the one we'll be telling people about. Probe 7's preamble reads, in the doctor skill, that *registration is not evidence* — Codex accepts unknown event names without complaint and never fires them — and therefore this probe verifies **firing**. It then verified firing by piping a synthetic payload into the hook script. Which tests the script. Which bypasses harness dispatch entirely. Which passes cleanly on an install where the hook never fires at all.

The probe written to catch silent non-firing had silent non-firing.

That's the sixth instance, inside the artifact whose entire job was the fifth kind of mistake. We wrote it down in the doctor's own text and then walked past it, twice.

## What actually caught these

Worth being precise, because the obvious lesson here is wrong.

The per-task reviewers were genuinely good. They found #4 by reading a branch no probe reached. They found #6 — the best catch of the branch — by holding the probe's preamble against the probe's implementation. They also, at one point, refused a status the controller had asserted in prose and made it paste the verbatim output before the task could go green, which downgraded a "verified" to "verified pending re-probe." That is the reviewer-independence property this feature exists to make structural, working on the feature that makes it structural, before it shipped.

But re-reading code is not what found most of them. What found them, every time, was **constructing the state the probe didn't cover**: a second harness home, a machine where Codex never ran, a directory with zero role files, a `models_cache.json` full of garbage, a deliberately-writable control agent, a corrupted `hooks.json`. Six defects, six environments the author hadn't been standing in. The catching move was never "look harder at the code." It was "go stand somewhere else."

## Three facts about Codex 0.146.0, measured

Not read from documentation. Logged from a real turn:

- **A `Stop` event exists.** `FIRED: ['SessionEnd', 'Stop', 'UserPromptSubmit']`. Our own `install-codex.sh` header said otherwise, and had said so since the day we wrote it. (The header now refutes itself no longer; it was one of eight findings in the documentation-truth pass.)
- **Unknown event names are accepted silently and never fire.** A registered `BogusEventXYZ` produced no error, not even under `--strict-config`. Registration is genuinely not evidence — which is why probe 7 said so, and why probe 7 saying so was such a good joke at our expense.
- **Tool events need `"matcher": "*"` or they silently never fire.** Same workload, two registrations: **zero** `PreToolUse` invocations without the matcher, `{'PreToolUse': 4, 'PostToolUse': 1, 'Stop': 1}` with it. Lifecycle events don't need one. So `install-codex.sh --verify` learned to assert the matcher's *value*, not merely its presence — a regression dropping that one asterisk would otherwise have sailed through with a clean bill of health.

And the reason edit-detection lives on `PreToolUse` at all: Codex's `code_mode_host` buries a real file edit inside a JavaScript string in the transcript (`await tools.apply_patch("*** Begin Patch…")`), while the `PreToolUse` payload hands over `tool_name: apply_patch` unwrapped. We were never going to parse that string, and now we don't have to.

## The gap we are not softening

**Codex-side `sandbox_mode = "read-only"` is UNVERIFIABLE non-interactively on this machine.** Not "probably fine." Not "verified by inspection." The enterprise `approval_policy` requirement rejects every spawned write before the sandbox setting is consulted, and the writable control dies the same death, so no non-interactive experiment on this laptop can distinguish enforced from unenforced. An interactive session where a human answers the approval prompt would settle it. Nobody has run one.

The Claude side **is** verified: with `disallowedTools` present the dispatched agent's tool pool omits `Write`, `Edit`, and `NotebookEdit`; with the line removed they appear. Control and case diverge, so the probe discriminates.

Half a success criterion, marked half. The spec says so, the skill says so, the doctor says so, and now the retro says so. The temptation to round it up to "verified on both harnesses" was real and is precisely the temptation this repo exists to resist.

## The numbers

- **18** commits, **17** files, **2,419** insertions
- **6** role files (3 roles × 2 harnesses), **2** hooks, **1** skill, **1** new doctor probe with **8** sub-probes
- **8** tasks, **8** implementers, **8** independent reviewers, **1** whole-branch review
- **6** instances of the signature defect — **1** of them inside the probe written to catch that defect
- **0** Critical findings in the whole-branch review; **5** Important, **3** Minor, **2** deferred
- **8** documentation-truth findings, all fixed
- **0** `PreToolUse` firings without `"matcher": "*"`; **4** with it, same workload
- **13/13 probes passed** → **1 of 13 probes FAILED** on the same corrupted `hooks.json`, before and after the `--verify` fix
- **2** ways the doctor's model check could lie (false pass on zero files, false `UNKNOWN MODEL` on malformed JSON); **0** now
- **1** success criterion still marked UNVERIFIABLE, deliberately

## What we learned

- **Construct the state the probe doesn't cover — that is the catching move.** Re-reading code found almost none of the six. Building the environment the author wasn't standing in — second home, absent cache, zero files, corrupt config, writable control — found all of them.
- **A control that fails identically to the case under test proves nothing.** Always run the control that is *supposed to succeed*. If it doesn't, your probe is measuring something else and you don't yet know what.
- **Test capability, not behavior, when the prompt already forbids the behavior.** A well-instructed agent obeys whether or not the gate exists, so obedience is not evidence of a gate. Ask what tools it *has*.
- **Universal quantifiers over empty sets are the most confident lie a probe can tell.** "All N are fine" must print N. A check that cannot distinguish "all good" from "nothing checked" is decoration.
- **A false failure costs more than a crash.** The malformed-cache bug fabricated a finding instead of surfacing an error, which sends a human debugging something that was never broken.
- **A probe's preamble is a claim, and claims get audited.** Probe 7 wrote down the exact failure mode it then committed. When an artifact explains why the naive approach is wrong, read its implementation *against that paragraph*, because the paragraph is the strongest available spec.
- **Independent review earns its cost, and it earns it fastest on the reviewer's own machinery.** The reviewers found the branch nobody executed, found the probe that tested itself, and refused a prose "verified" until output was pasted. That is the feature working before the feature shipped.

## What's next

An interactive Codex session to close the one open criterion — a human, an approval prompt, and thirty seconds — after which the doctor can stop hedging. Then stick time in the executor seat, watching whether the nudge actually fires on real sessions rather than on payloads we hand it, because the July retro's lesson (*only the wire verifies the harness*) is the one this branch demonstrated six times and still hasn't finished paying for. The evidence appendix at `docs/superpowers/evidence/2026-08-02-two-model-role-routing-evidence.md` carries the verbatim measurements, since the SDD ledger they came from is gitignored and would otherwise evaporate.

We set out to make review structurally independent of implementation. We spent the day discovering that our probes were not structurally independent of the laptop they ran on — which is the same bug, one layer down, and now written where the next cycle will find it.

**The one sentence to carry forward: a green probe is a claim about the environment it ran in, so before you trust it, build the environment it did not cover and watch it go red.**

Rest in vacuous truth.
