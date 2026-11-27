# Retro — Third Edition Recalibration — The One Where the Ratchet Got a Reverse Gear

*(Opens the November arc. August [bound the tiers to roles](2026-08-02-two-model-role-routing.md) and learned every probe was right somewhere else. Then the repo sat for four months while two vendors shipped a model generation each, and this cycle is what four months of standing still costs.)*

## Mission

The question that opened the cycle was plain: given what has changed in harnesses and models since August, how should the guidance change? The honest first answer was a list of fourteen things, and the second answer was "all of them, please."

The list had a spine. The evidence disciplines — verify, probe, confirm before the irreversible, write the retro — had aged well and needed nothing. What had aged badly was everything about *pacing*: step ceilings, mandatory brainstorms, plan-before-first-edit, a planner dispatched in front of every change. All of it was calibrated for a weaker model, and the calibration playbook only knew how to turn one way. `models-and-harnesses.md` said that any urge to relax a discipline was "the honeymoon talking." So nothing ever relaxed. The August feature shipped six role files, a skill, and two hooks behind a 1,262-line plan.

Done was going to look like: a rulebook that can loosen on evidence as well as tighten, roles pointing at models that exist, skills that agree with their playbooks, a DevOps section that deploys what it tests, and a package you can install and remove without a 585-line shell script editing your settings.

## What happened

**The ratchet.** `model-calibration.md` is now titled "Both Directions." The rules are split by one test — *would a perfect executor still need it?* — into evidence rules, which never move, and pacing rules, which get re-measured every model generation. `the-loop.md` grew three tiers (trivial, routine, consequential) and the planner role lost its hard-coded five-minute ceiling. The upgrade checklist's fourth step is the revert question aimed at the rulebook itself: would the output differ with this rule removed? Which meant we needed a way to answer it.

**The seat that lied.** The two-model loop declared its seat in a line of frontmatter: `seat: executor`. The doctor probe printed it faithfully. Meanwhile the default model on the machine had been changed to the planner tier, so every session was a Fable being told it was the weaker orchestrator and must go ask a Fable for permission to edit. A declared seat goes stale the day someone runs `/model`; the skill now derives it each session from the model in the chair and the planner's binding, and the doctor derives it the same way. (It reports `planner seat` on this machine. It reported nothing wrong in August, because in August nothing was.)

**The tier name that changed rank.** The Codex role files pointed at `gpt-5.6-sol` for planning and `gpt-5.6-terra` for execution. The first draft of our own recommendation said those ids "were real as of July," which was true and useless: the user pointed out that current Codex runs 6.2. Worse than stale — in 5.6, Sol was the flagship; in 6.2, Sol is the everyday tier and a new name sits above it. Bumping the version number in place would have quietly demoted the planner and the reviewer to the middle tier with every id still resolving. The existing doctor probe checks that an id is *known*. It had no way to notice an id that was valid, a generation old, and the wrong rank. It has one now, and the upgrade checklist's first step reads: re-point by rank, never bump the number.

**The skills that grew their own opinions.** Each skill was supposed to be a thin wrapper around a playbook. Reading them side by side: the deploy skill said to drain and remove the old color after the smoke test, and its playbook said the old color *is* the rollback. The pipeline skill recommended "git-flow with trunk-based development," which is a sentence about two opposite things. The gotchas skill kept a "greatest hits" list that had become a second, different catalogue. The failure-modes skill listed seven failure shapes, and they were not the playbook's seven. Our own rule — extract regardless of stability if duplicates are drifting silently — had been sitting two directories away the whole time. Skills now say when to load the playbook and what order to work in, and restate none of it. The four DevOps skills went from 140 lines to 95 and stopped arguing.

**The catalogue of dated beliefs.** Thirty DevOps gotchas, each stated with a playbook's authority, none carrying a date or a version. Every entry now ends with a provenance line: when it was recorded, what tool version it was about, and a command that checks whether you are exposed. Writing the checks meant running some, and #16 fell over. It said `set -e` does not abort on a failed command substitution in a plain assignment. On this machine: `bash -c 'set -e; F=$(false); echo masked'` prints nothing. It aborts. Only the `export` and `local` forms mask the failure. The entry's title had been right and its body had been wrong since April, and it survived two editions because nothing in the loop re-tests standing beliefs. One probe, eight months late.

**Deploy what you tested.** CI built an image, scanned it, started it. The deploy script then ran `git pull` and built a second image on the server. Our own reviewer role file instructs: check that what was verified is the thing that shipped. The playbooks now build once, push by digest, and deploy that digest, and the deploy manifest is written with `jq --arg` — the same playbook that forbade building JSON by interpolation had been doing it with a heredoc four sections later.

**The package.** The repo is now a Claude Code plugin: `claude plugin validate` passes, eighteen skills, three agents, hooks registered from the plugin instead of spliced into `settings.json`, and the always-on rules delivered by a `SessionStart` hook because a plugin cannot contribute a `CLAUDE.md` block. We proved the wire rather than the file: a real session loaded with `--plugin-dir` quoted the fragment back with a resolved path, and quoted a skill's playbook pointer with `${CLAUDE_PLUGIN_ROOT}` substituted. `install.sh` stays as the fallback and gained `--uninstall`, which on its second test run deleted the backup it had made on its first. (Back up only when something is about to change, and never over an existing backup. Found in a temp directory, which is the entire reason installers get tested in temp directories.)

**The measurement that measured us.** Five eval cases, each run with the plugin and without. Four of five: both arms pass. The plugin changed nothing a single-turn question could detect — not the result we wanted, and exactly the result the upgrade checklist exists to take seriously. The fifth was better: on the smallest model, *with* the plugin, one run refused to give a one-word typo fix until it could verify a file it had been told it could not see. Our freshly rewritten always-on fragment said "a belief nobody probed is a hypothesis," and the small model had dutifully applied it to the user's own sentence. The first thing the eval suite ever caught was its author's fragment making a model worse. The fragment now says that rule is about systems, not about the request.

## The numbers

- **14** recommendations, **14** implemented; **68** files changed, roughly **1,800** lines added, **770** removed
- **18** skills, **3** role agents, **7** hook scripts, **1** workflow script, **5** eval cases, in **1** plugin (was 0)
- **30** gotchas with a provenance line (was 0); **1** found factually wrong by its own check
- **4** skills found contradicting or diverging from their own playbooks; **0** restating them now
- **140 → 95** lines across the four DevOps skills
- **1,305 → 1,584** lines across the two installers — the plugin did not shrink them, because the fallback stayed and learned to uninstall (and then learned to do it safely)
- **18** review findings, **11** verified by running; **3** of them ways the new uninstaller could destroy something it did not install
- **362 → 205** words in the always-on fragment (the first attempt at "short" was 332)
- **5** eval cases, **0** showing the plugin improving an outcome, **1** showing it hurting one
- **13/13** Codex installer probes passing in an isolated home; **0** runs against a real Codex, which is not installed on this machine
- **0** end-to-end runs of the audit workflow script

## What we learned

- **A checklist that only tightens is a ratchet.** Give every pacing rule a way to be retired on a measurement, or the rulebook becomes a fossil record of every model you used to have.
- **Declare nothing you can derive.** The seat, the tier, the install path: each went stale as a declaration and is now computed where it is used.
- **A valid id is not a current one, and a tier name is not a rank.** Probe for staleness and for rank, not only for resolution.
- **A wrapper that restates will eventually disagree.** Point at the source or be the source. Never both.
- **Write the check next to the belief while you still know the version.** The check is what found the wrong entry; eight months of rereading had not.
- **The first job of an eval suite is to embarrass its author.** Ours did, on run one. An instrument that only ever confirms is not measuring.
- **A destructive path must be tested against things you did not put there.** Our uninstall test contained only our own files, so it could only ever show that we remove our own files. The reviewer's first move was to plant a stranger.
- **Our own estimate was wrong in the direction we liked.** We said the plugin would retire 1,300 lines of installer. The installers grew instead. The claim was written before the work, and nothing checked it until this section did.

## What was not verified

Stated plainly, because a retro that hides these is the failure mode this repo was written about:

- The Codex side was exercised only by running the installer into a temp directory. The 6.2 model ids come from third-party write-ups and one vendor docs page; the TOML role files were not parsed by a TOML parser (none on this machine's Python). The doctor's cross-check against Codex's own model cache is the probe that will settle it, on a machine that has Codex.
- `audit-fleet.js` was syntax-checked and never run. Its header says so.
- The cross-vendor review command in `two-model-loop` was written without the other CLI present.
- The new CI and deploy guidance (App tokens, OIDC, the self-approval setting, zizmor, dependency cooldown) is written from knowledge, not from a pipeline built this cycle.
- The eval suite is small and single-turn. It can show the plugin doing harm; it cannot yet show it doing good.
- The live install on this machine was deliberately left alone. It is still the August copy-install.

## The review that requested changes

We built the reviewer role in August on the claim that a model should not be the only one certifying its own work, and then this cycle put the claim to the test by handing the whole diff to `gk-reviewer` — read-only, fresh context, given the fourteen-item plan and pointedly not given our summary. It came back **CHANGES REQUESTED** with eighteen findings, eleven of them verified by running something.

The worst were in the feature we were proudest of. `--uninstall` removed every hook registration under the install's `hooks/` directory, including one the reviewer planted to stand in for the user's own. With an unparseable `settings.json` it printed a cheerful `? hook registration(s) removed` over a backup that did not exist. With the end marker missing from `CLAUDE.md` and `--force` given, it deleted everything the user had written after the block and reported that the rest of the file was untouched. All three passed our own temp-directory test, because our test only contained things we had installed. The uninstaller now matches registrations by exact script path, refuses to touch a block it cannot find the end of, writes through symlinks instead of replacing them, takes a timestamped backup only when something is about to change, and removes only directories it emptied.

The review ledger had the mirror-image flaw: we had widened what counts as a review and let in a `gk-executor` named `fix-review-comments`, an unrelated tool call titled "Needs Review," and `claude plugin install pr-review-toolkit` — while missing `git diff | codex exec "Review this diff"`, because the first word was `git`. A false review silences the backstop for the rest of the session, so that list is now narrow on purpose and every case above is a regression probe.

And it caught two things that were simply wrong on the page. The CI playbook told readers that release-please "needs" the setting that lets Actions create and approve pull requests, three paragraphs after recommending the App token that makes the setting unnecessary — we had carried an old instruction forward and built a new warning on top of it. And the build-once flow did not close: it scanned before it pushed, and deployed an image built before the version bump. The flow is now one release-triggered workflow whose deploy job needs the scan of the digest it deploys.

It also counted the always-on fragment we had called "short": 332 words, against 362 before. It is 205 now.

Nothing was approved by the author's say-so. Every finding marked "verified by running" was re-run after its fix.

## What's next

Run the doctor on a machine with Codex and let the model cache rule on the role ids. Run the audit fleet once and write the date in its header. Move the live install to the plugin (`./install.sh --uninstall`, then two `claude plugin` commands). And write eval cases with tools, files, and more than one turn — the kind of work the playbooks claim to matter for — so that the next time the question is "which of these rules still earn their place," there is something better than five prompts to ask.

The lesson for the next loop, in one sentence: **when the model changes, re-measure the rulebook before you trust it — and measure with something that is allowed to tell you no.**
