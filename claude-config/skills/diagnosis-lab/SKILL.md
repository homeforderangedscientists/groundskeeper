---
name: diagnosis-lab
description: Use when debugging — especially a bug class that has recurred, a fix designed from a ticket's framing, a bug that only reproduces in a debug/preview surface, or a wedged test runner. Build the diagnostic surface before the fix; read the trace before believing the issue; hunt a fixed bug's siblings one layer deeper. Complements `superpowers:systematic-debugging` (which owns the debugging sequence) with the lab layer — instruments, traces, and sibling hunts.
user-invocable: true
argument-hint: "[bug or bug-class to diagnose]"
---

# Diagnosis Lab

Load `~/.claude/playbooks/diagnosis.md` for the full playbook.

`superpowers:systematic-debugging` owns the debugging sequence — reproduce, isolate, hypothesize, test — and fires on any bug. This skill is the *lab* layer on top: what to build and read when the sequence needs evidence that doesn't exist yet, and what to do after the fix confirms.

The scarce resource in debugging isn't fixes — I can generate plausible fixes indefinitely — it's *evidence*. These are the moves that manufacture and read evidence.

## Apply when

- The same class of bug has shown up a second time
- A fix is being designed from a ticket/issue description rather than from captured evidence
- A bug reproduces only in a debug page, replay tool, or preview environment
- The test runner / bundler / build hangs or fails in files the change didn't touch
- The second fix just failed the same way as the first

## The moves

1. **Read the trace before believing the issue.** The ticket's diagnosis — including tickets I filed — is a hypothesis. Pull the actual evidence for the actual failing case (persisted trace, raw payload, log line at failure time) and check the ticket's story against it *before* designing anything. A whole subsystem was once drafted for a "hedge suppression" bug whose real cause was one missing word in a keyword list.

2. **If there's no trace to pull, build the instrument first.** Persist the decision trace at decision time (not reconstructed later). Add a replay playground. Make diagnostics exportable so a bug report carries its own evidence. Ship that *instead of* the fix — then fix the backlog, which falls in batches. Hand-reproducing a state-dependent bug pollutes the state, and re-running today's code tells you what today's code does, not what last week's did.

3. **After every confirmed fix, hunt the siblings one layer deeper.** Turn the root cause into a search: where else does this pattern appear? Which other layer does the same job? What else is masked by the same client? Ten minutes of grep beats a future full diagnosis. (One failure mode was found three separate times in three layers — three diagnoses that could have been one diagnosis and two greps.)

4. **When the bug only reproduces in the lab, suspect the lab's frozen state.** Stateful production rules (rotation fairness, cooldowns, caches) misbehave against a playground that loads state once and never writes back. Fix the playground with an explicit bypass flag; production ships byte-identical.

5. **When the runner wedges, suspect the runner.** Failures in files you didn't touch, at speeds that make no sense, are the tooling talking: try a different pool mode, clear the tool cache (`rm -rf node_modules/.vitest`), retry the build. If a configuration works, adopt it, note the mystery, move on — investigation depth follows blast radius. Some reds are just the registry having a moment.

## Run sheet

The moves above, as steps. Work them in order — the order *is* the discipline.

1. **Write the bug's claimed story in one sentence** (from the ticket, the user, or your own hunch). Label it HYPOTHESIS.
2. **Pull the primary evidence for the failing case**: persisted trace, raw payload, log line at failure time, the actual HTTP response. Paste it. If it contradicts the story, the story loses — rewrite the hypothesis before designing anything.
3. **No evidence to pull?** Stop. Build the instrument first — persist the decision trace at decision time, add the replay/export path — and ship *that* as this cycle's deliverable. The fix rides the next cycle, with evidence.
4. **Reproduce before fixing.** State the exact command/interaction and the expected-vs-actual output. Can't reproduce → back to step 2, not forward to a fix.
5. **Fix, then verify against the same reproduction** — same command, output pasted, compared line-for-line with step 4's.
6. **Hunt siblings while it's hot**: turn the root cause into a grep (`grep -rn <pattern>` one layer up and one layer down); list every hit as fixed, false-positive, or ticketed.
7. **If it only reproduces in the lab**: check what state the lab froze; fix the *playground* with an explicit bypass flag; production ships byte-identical.
8. **If the runner itself is wedged** (failures in untouched files, nonsense speeds): clear the tool cache, flip pool/config, retry once. Works → adopt, note the mystery, move on. Investigation depth follows blast radius.

## Anti-pattern

Re-reasoning about source code as a substitute for evidence. It produces confident, plausible, unverifiable diagnoses — and each one consumes a fix-deploy-observe cycle to disprove. When the second fix fails the same way as the first, stop fixing and start diagnosing (`verification-semantics`).
