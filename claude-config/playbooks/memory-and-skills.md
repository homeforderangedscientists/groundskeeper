# Memory and Skills

> Persistence. Memory is what makes the loop stick from Tuesday to Thursday. Skills are where repeated corrections live as executed procedures instead of hoped-for habits.

## Memory hygiene

### Memory has four types. Use the right one or it rots
**Why:** User facts, feedback, project state, and reference pointers have different staleness profiles. Mixing them produces a junk drawer where nothing is trusted because some of it is always wrong.
**How to apply:** User preferences → **user memory**. Corrections from past conversations → **feedback memory**. Sprint cycle, current version, live project state → **project memory**. Pointers to Linear/Slack/external docs → **reference memory**. Write the type at the top of every memory file. Claude Code's native memory now carries exactly these four types in each file's frontmatter, so there the typing is done for you; what the harness does not do is everything below — probing, pruning, and saving the why.

### Stale memory is worse than no memory
**Why:** An agent with no memory asks. An agent with stale memory acts — confidently, on last quarter's facts, with no tell that anything's wrong. The lookup the first agent would do is the one the second agent skips.
**How to apply:** When you read a memory line and it's wrong, fix or delete it in the same turn. Not "I'll clean that up later." Later is the bug. Budget a memory pass at the end of every release, with a bias toward deletion.

### A belief you've never probed is a hypothesis, not a memory
**Why:** Worse than stale is *never-true*: memory, the instructions file, and PR descriptions will all confidently repeat a belief that was false at birth, because nothing in the loop re-tests standing beliefs — verification fires on changes. Case study: instructions file + auto-memory + weeks of PRs asserted branch protection; the first API call anyone ran returned `404: Branch not protected`. *"Both were lying. Not maliciously. Just confidently. For weeks."*
**How to apply:** For any memory line asserting a *protection or property of the world* (branch rules, backups, monitoring, "X reads Y"), attach the probe — the command whose output proves it — and run it at write time and at audit time (see `audits.md`). No cheap probe? Mark the line explicitly unverified.

### File your neighbor's scars, keyed to the trigger that will make them yours
**Why:** Across a fleet of projects, the most valuable memory entries are bugs that haven't happened to you *yet* — a sibling repo hit them, and a nameable trigger (dependency bump, platform migration, copied config) will bring them to you. Case study: a sibling's WebSocket-at-import deploy failure, filed as theoretical, was retrieved as a live fix in a third repo two days later — *"we imported the cure with the disease."*
**How to apply:** When a sibling project hits a bug whose cause you share, write the entry in *your* project's terms: trigger ("when we bump X past Y"), symptom, cure. New projects inherit the fleet's scars through their instructions files, the way they inherit its Dockerfiles.

### Save the why, not just the rule
**Why:** A year from now, "always use X" is unfollowable when X conflicts with the new architecture. "Always use X because Y bit us in v4.0" lets future-you decide whether the rule still applies or whether the world moved on.
**How to apply:** Every feedback memory needs a **Why** line and a **How to apply** line. Always. If you can't write the why, you don't understand the rule well enough to save it.

### Don't memorize what the code already says
**Why:** File paths, function names, module boundaries, route registrations — all one grep away. Duplicating what the code says is how memory silently disagrees with reality the moment someone renames a file.
**How to apply:** If you can find it with one grep, don't put it in memory. If it lives in `git log`, don't put it in memory. If a test asserts it, double-don't — the test is already the source of truth.

## Skills

### Skills are procedures with discipline. CLAUDE.md notes are facts you hope get followed
**Why:** A procedure buried in CLAUDE.md is ambient noise — I read it and don't follow it because it wasn't invoked. Skills are executed on purpose, step by step.
**How to apply:** If a thing must happen reliably, it needs a host other than my attention. Promote "remember to do X" from CLAUDE.md to a skill that executes X.

### Rigid skills exist for a reason. Don't adapt the discipline away — and don't invoke it where it doesn't apply
**Why:** Rigid skills (systematic debugging, verification-before-completion) feel like overkill in exactly the moments they're needed most — when you're tired, when you're sure, when the fix is "obvious." The opposite failure is as real: a rigid skill fired on work it was not built for is ritual, and ritual teaches that gates are theater.
**How to apply:** Two separate decisions. *Whether* the skill applies is a judgment about the task's tier (`the-loop.md`) — make it out loud. *Once it applies*, do the exact sequence; "I'll skip step 3 because I already know" is the thought the skill exists to interrupt. Evidence skills (verification, probes) apply at every tier. Pacing skills (brainstorming, written plans) apply to consequential work.

### Write a skill after the third correction
**Why:** The first correction is a one-off. The second is a pattern. The third is the moment "I keep saying this" becomes "the system should enforce this." Promoting earlier wastes a skill slot on a fluke; promoting later means you've spent a week re-typing the same sentence. Three is the elbow of the curve.
**How to apply:** Count your corrections. When you catch yourself typing the same correction into a fresh conversation for the third time, stop — that's the promotion line. Decide: skill, hook, or infrastructure change (rip out the thing that makes the old mistake possible). *Tier qualifier:* on a weaker model, promote at the **second** occurrence — instruction retention drops with tier, so the elbow of the curve moves left (see `model-calibration.md`).

### Ship the cheap defense now; schedule the clean refactor for a quiet phase
**Why:** For a drift-prone seam (two representations that must move in lockstep), the structural fix done *while something else is urgent* is done badly, and ignoring the seam is a production bug on a timer. Case study: a dual-maintained column list got an eight-line warning comment mid-release, then a `jsonb` refactor two releases later in a deliberately boring cycle — *"the cheap defense bought us the right time."*
**How to apply:** Ship the cheapest thing that stops the next editor from stepping in the seam (loud comment at both sites, lint rule, assertion); file the structural fix with enough context to execute cold; actually do it in the next maintenance cycle. The comment is a bridge, not a destination. *Corollary:* rigor budgets are per-audience — debug tooling may take documented shortcuts user-facing code can't, "because their audience can read the source."

## When to promote vs when to duplicate

Promotion has a cost: a shared abstraction is code every consumer becomes coupled to. Abstractions over code that isn't *actually* duplicated yet are worse than the duplication they claim to fix.

- **Extract when the pattern has stabilized** across callers and nobody is inventing new variants.
- **Don't extract while the second caller is still finding its shape** — duplicate for now, revisit later.
- **Extract regardless of stability if duplicates are drifting silently.** Drift is the more dangerous failure — when one copy forgets an edge case the others handle, the bug appears only on the path nobody tested.

The test has two parts: (1) is the logic still finding its shape (duplicate) or has it stabilized across callers (extract); and (2) are the copies drifting silently (extract regardless).

## Prune what never fires — and what fires without changing anything

Promotion has a mirror: every installed skill costs description tokens in every session forever, so skills that never fire are debt, not insurance. Firing is necessary and not sufficient: a skill can fire daily and change nothing, because the model would have done the same without it. Ask the revert question of the skill itself — *would the output differ with the skill removed?* — and answer it with a measurement: `claude plugin eval` runs each case in `evals/` with the plugin and without it and reports the difference. A skill whose cases score the same in both arms is a *candidate* for dead weight at this model tier (`model-calibration.md`, the upgrade move) — a candidate, because the instrument is only as good as its cases. The suite shipped here is a starting set of single-turn prompts; on its first run no case told the two arms apart, which says more about the cases than about the skills. Do not prune on it until it has cases that exercise the skill in question, with tools and more than one turn.

Two instruments, then. Firings first. The usage ledger (`~/.claude/skill-usage.jsonl`, written by the `skill-usage-ledger.sh` hook) measures firings so nobody has to count. At each edition cycle — or any retro where the skill roster feels heavy — aggregate and read the bottom of the list:

```bash
python3 -c "import json,collections; c=collections.Counter(json.loads(l)['skill'] for l in open('$HOME/.claude/skill-usage.jsonl')); [print(f'{n:5d}  {s}') for s,n in c.most_common()]"
```

A zero-fire skill gets one question before deletion: is it dormant-by-design (rescue protocols, incident skills — insurance you *hope* never fires) or dead weight? Then effect:

```bash
claude plugin eval <path-to-plugin> --runs 3   # WITH / W-OUT / Δ per case
```

Firing counts say which skills ran; the eval delta says which changed the output; only retros say which ones helped. Prune on all three. A ledger with a few rows in it is not yet evidence of anything — check its date range before reading its bottom.

## See also

- `workspace.md` — the five layers (memory is one of them)
- `audits.md` — the audit pass that re-runs the probes
- `the-loop.md` — correct drift early, budget a memory pass per release
