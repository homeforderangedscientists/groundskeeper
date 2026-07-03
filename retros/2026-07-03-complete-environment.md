# Retro — Complete-Environment Installer — The One Where the Groundskeeper's Own Gate Was Unlatched

*(A sibling to [the second-edition retro](2026-07-03-second-edition.md), same day, different arc: that one wrote the book; this one made the install honest. Two missions, two retros — arc, not tag.)*

## Mission

Audit the installed config against the second edition and the mid-2026 marketplace, and answer four questions: what belongs in the always-on instructions file, which public skills to adopt, which of ours are redundant, and what's missing. Then — scope grew the honest way, one user sentence at a time — make the installer produce a *complete* environment, do the whole punch list, and check it all in at once.

## What happened

Four mining agents went out in parallel — one each for the playbooks, the skills, the v2 narrative, and the public marketplace — and one context did all the writing, which worked exactly as well as it did this morning. Fan out the reading, never the pen. The marketplace agent came back with the finding that reordered the whole recommendation: across superpowers (fourteen skills, actively shipped), the official skills repo, and **255 plugins in the official directory, nobody ships retro discipline.** Our weirdest skill is our moat. Nothing local was redundant; two skills just needed to learn that `/verify` and `/security-review` exist now.

Then came the audit's best catch, and it wasn't in the repo. We ran `claude plugin list` on the very machine that hosts the playbook preaching *a protection you've never tested is a protection you don't have*, and it said: **No plugins installed.** The five playbooks that "layer on superpowers" had been layering on air. The installer's defense was a Next-steps line — "install superpowers if not present" — printed after success and scrolled past forever. A prayer, not a probe.

So the installer learned to keep its own promises. A `PLUGIN_DEPS` table, marketplace add, install, and — because exit codes are prose too — a re-probe of `claude plugin list` before claiming victory. The live-fire test installed superpowers v6.1.1 into the real config on the first run. When the ask widened to "comprehensive," we went to add `webapp-testing` and `skill-creator` and discovered you can't: anthropics/skills sells exactly three bundles, and both skills live inside `example-skills` alongside ten roommates. You install at the seller's quantum, not yours. We wanted a Playwright harness and a skill-writer; we also now own a Slack GIF factory. (It can stay. It pays no rent.)

The final wave shipped the rest of the punch list in one motion: the CLAUDE.md fragment lost its inventory sections (always-loaded tokens listing skills that self-trigger anyway), five skills got their layering declarations, and three new skills arrived — `trust-boundaries`, `memory-hygiene`, and `groundskeeper-doctor`, whose probe 5 fires a fake force-push through the guard just to hear it say no. And the guard itself: a PreToolUse hook that hard-blocks bare force-pushes, deletion refspecs, and `rm -rf` pointed anywhere load-bearing, tested against fourteen block/allow cases before it ever met the real settings.json. The doctrine had been saying "hooks make automation non-negotiable" while shipping zero hooks; now there's an exhibit. The settings.json merge was rehearsed on a decoy file with assertions before touching the real one — which is how you edit a stranger's config even when the stranger is you.

One commit, `e60f1f2`, pushed. Mid-session, the harness quietly hot-loaded the new skills into the very conversation that wrote them — the install verifying itself from the inside.

## The numbers

- **0** plugins installed on the dogfood machine at session start (the whole retro in one stat)
- **255** plugins in the official directory; **0** covering retro discipline
- **4** mining agents out, **1** pen
- **2** plugins now installed and probed (superpowers 6.1.1, example-skills) — **12** skills in the bundle, **4** we actually wanted
- **14** hook test cases; `--force-with-lease` passes, `rm -rf node_modules` passes, `rm -rf ~` meets exit **2**
- **3** new skills, **1** hook, **1** fragment trimmed
- **35** files, **2,608** insertions, **1** commit
- **2** items deliberately deferred to the long-term backlog (plugin packaging, publishing the retro skills)

## What we learned

- **A dependency you only mention is a dependency you don't have.** The Next-steps reminder was the installer's version of verification theater: text where a probe should be. If it matters, install it or prove it — then re-probe after installing, because install commands are prose too.
- **You can't declare uniqueness without reading the shelf.** The extraction retro taught us not to declare redundancy without reading both sides; the mirror lesson is that we didn't know retro discipline was our moat until an agent actually swept 255 plugins. Both directions of "is this needed?" require evidence.
- **Upstream bundles set your granularity.** We designed a two-skill recommendation and installed a twelve-skill reality. When you adopt from a marketplace, the unit of adoption is theirs, not yours — plan for the roommates.
- **When the doctrine names an enforcement layer, ship at least one exhibit.** "Hooks make it non-negotiable" was a sermon with an empty collection plate for two editions. One working guard teaches the pattern better than the paragraph ever did.

## What's next

Stick time. The backlog holds the two big swings — package groundskeeper as a proper plugin (killing the install-drift bug class the hard way) and publish the retro skills into that 255-plugin silence — and both wait until these skills have earned opinions through use. The doctor makes the waiting safe: the gate gets rattled on schedule now, by a skill whose whole job is disbelieving the install.

The groundskeeper finally walked his own grounds. The gate was unlatched. It isn't anymore.
