# Golden example — four agents out, one pen (a report-only fan-out)

A real dispatch from 2026-07-03: audit an installed config against a 70-rule playbook doc and the public plugin marketplace, then produce one recommendation. Too much reading for one context; exactly one synthesis. The topology follows.

## The decomposition

Four report-only agents, partitioned by **source material** (the read-side analogue of file-boundary ownership — no two agents read for the same conclusion):

| Agent | Assignment | Return contract |
|---|---|---|
| 1 | 19 playbook files | per-file: purpose, trigger, 3–6 bullet distillation, generic-vs-stack-specific, declared dependencies |
| 2 | 12 skill files | per-skill: frontmatter verbatim, pointer target, unique-vs-delegated content %, cross-references |
| 3 | the 52k-token narrative doc | thesis, per-chapter claims, deployment guidance, second-edition deltas |
| 4 | the public marketplace (web) | per-item: name, source, description, maintenance signal; flag anything unverifiable |

Each prompt specified the *shape* of the return ("raw structured data, not prose for a human") — the interface-first move, applied to reports. The contract is what let four answers merge without a normalization pass.

## The merge point

One context — the dispatcher — read all four returns and wrote the recommendation. Nobody else wrote anything. This is "fan out the reading, never the pen": synthesis quality comes from one voice holding all the evidence, and the merge point (the final document) was owned by exactly one writer, updated last.

## What the topology prevented

- **No agent graded its own homework.** The marketplace agent didn't decide what was redundant; it reported what exists. The dispatcher, holding both the local inventory and the marketplace sweep, made the redundancy calls — and the load-bearing finding (*retro discipline is absent from all 255 official plugins*) survived because the reporter was told to flag what it *couldn't* verify, and did (install counts, unverified; noted as such in the final answer).
- **No shared-state contamination.** Report-only isolation still applied: the read-side agents ran greps and web fetches, not package managers — but the dispatcher's own live-fire test later that session (`claude plugin list`) is what turned a report into a verified fact. Reports propose; probes confirm.
- **Wall-clock:** the four ran concurrently while the dispatcher read the two smallest artifacts itself. Sequential reading of the same corpus was the alternative — roughly 4× the elapsed time, in one context window that would have summarized itself into mush by the end.

## By the numbers

- **4** agents dispatched in one message (concurrent), **1** writer
- **~218k** subagent tokens spent on reading the dispatcher never held
- **0** files written by any subagent; **0** merge conflicts (nothing to conflict)
- **1** finding that reordered the whole recommendation — from the agent whose material the dispatcher couldn't have read directly (the live marketplace)

## The transferable shape

Partition by source, contract the return shape, keep the pen singular, and treat every subagent claim about the world as a hypothesis until the dispatcher (or a probe) confirms it. This is the two-stage-review principle applied to research: the reporter and the judge are never the same context.
