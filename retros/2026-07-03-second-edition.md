# Retro — Playbook Second Edition — The One Where the Playbook Ate Its Own Dog Food

## Mission

The first edition was extracted in April from four projects' retrospectives. By July the practice had lapped the book: dear-tuesday ran an entire project arc (twenty retros) under rules the book didn't have yet, how-soon shipped v6.x in waves with disciplines the book had never named, and the fleet grew instruments that share scar tissue across repos. Mission: author the second edition from the new retro corpus, generalize it so a non-Claude model (GPT, GLM, Qwen) in a non-Claude-Code harness (Codex, opencode, Cursor) can consume it, and bring the installable playbooks and skills along.

## What happened

Two mining agents read the post-April corpus in parallel — one took dear-tuesday's twenty retros, the other took how-soon v6.x, antiphon, almanac-of-one, hey-kids, and the groundskeeper extraction retro itself. The extraction retro earned its keep immediately: its lesson — *don't declare redundancy without reading both sides* — set the method for the whole edit. Every v1 rule was kept, qualified, or extended only after the new evidence was read against it; nothing was merged on vibes.

The second edition grew three chapters the corpus demanded. §10 (Diagnosis — build the lab) arrived nearly complete from dear-tuesday's misfire arc — the release that shipped a trace column *instead of* a fix turned out to be the most rule-dense story in the new corpus. §15 (Audits) was promoted from a coda aside after the audit-fleet evidence (four agents, ten minutes, eighteen issues) made "aside" untenable. §2 (The model and the harness) is the generalization chapter — the layer-mapping table, model-tier-by-shape-of-work, and the un-leaking of `CLAUDE.md` into "the instructions file."

The build was mechanical where it could be: v2 started as a scripted copy of v1 with chapters renumbered by regex, then took the new material by hand. The one bug of the session was on-brand — a stray CJK character typed into the harness-portability paragraph of all places, caught by rereading the diff.

## The numbers

- **43 → 70** rules; **13 → 16** chapters (3 new); **4 → 6** case studies
- **~27** new retros mined (20 dear-tuesday, 4 how-soon v6.x, 2 antiphon, 1 almanac)
- **17** new Part V field notes; **7** failure modes (was 6); the loop gained a word (**explore**)
- **14 → 17** installed playbooks (`models-and-harnesses`, `diagnosis`, `audits`); **10 → 12** skills (`diagnosis-lab`, `systematic-audit`); **25 → 30** devops gotchas
- **2** mining agents, **0** files fought over (they read; one context wrote)

## What we learned

- **The corpus outgrows the book faster than the book notices.** Two and a half months of practice produced three chapters' worth of discipline that existed only as scattered retro lessons. The measurement interval for "is the playbook stale?" should be the fleet's release cadence, not the calendar.
- **Mining by fresh agents, synthesizing in one context, works.** The agents returned distilled lessons with quotes; the authorial voice stayed consistent because one context did all the writing. Fan out the reading, never the pen.
- **Generalization is mostly deletion.** Making the book portable to other models and harnesses required almost no new claims — just un-baking the filenames from the rules and saying out loud which parts were always model-invariant.

## What's next

The DevOps playbook is due the same treatment — the v6.x waves and the fleet's platform scars (compose project names, `_redirects` precedence, CLI-truncated secrets) went into the gotchas extract but not the full narrative. And when the next two projects finish their arcs, check the interval lesson above: if the corpus has three new chapters' worth again, the edition cycle is too slow.
