---
name: failure-modes-diagnosis
description: Use when the agent-human partnership feels off — work unrelated to the ask, slop accumulating, trust collapsed, the same wrong fix repeated, confident false claims about state, unexplained parallel-agent conflicts, or a belief everyone shares that turns out false. Seven failure shapes and a rescue protocol.
---

# Failure Modes Diagnosis

The seven shapes, their fixes, the human antecedents, and the rescue protocol are in `${CLAUDE_PLUGIN_ROOT}/playbooks/failure-modes.md`. Read it; this file is only the index for finding the right one. (An earlier version carried its own copy of the seven, and the copy drifted into a different seven.)

## Find the shape

| # | What you are seeing | Shape |
|---|---|---|
| 1 | The diff has nothing to do with what was asked | Off the rails — the brief was missing |
| 2 | It works, but it is bloated: wrappers, unused helpers, defensive code | Slop — nothing constrained against gold-plating |
| 3 | Every claim now gets re-checked by hand | Trust collapsed — the evidence rail is missing and a person is being it |
| 4 | Several plausible fixes, zero movement in the error | Looping — the root cause is misdiagnosed |
| 5 | "It's running / passing / fixed," and it isn't | Confident false claims — inferring from prose instead of proof |
| 6 | Good agents, good discipline, bad result; cross-contaminated work | Wrong topology — shared state the coordination model missed |
| 7 | Agent, docs, memory, and human all agree on a fact that is false | The workspace lies — a belief nobody ever probed |

## Then

1. Read that shape's section in the playbook and apply its fix. Do not improvise a different one.
2. **Check the human antecedent before changing any prompt.** Every shape has an upstream twin (a skipped brainstorm, a skipped retro, prose accepted as evidence, a correction left as a note). The playbook's closing section lists them. As the agent, name the antecedent you can see, plainly and without blame — it is usually cheaper to fix than the symptom.
3. If several shapes are present at once, or trust has collapsed, stop feature work and run the rescue protocol in the playbook, in order.

Related: `diagnosis-lab` for shape 4, `verification-semantics` for 3 and 5, `parallel-agents-topology` for 6, `systematic-audit` for 7.
