# Prereqs — What These Playbooks Lean On

Four playbooks point at skills from a companion plugin that execute a loop step at full weight (and the `diagnosis-lab` skill points at `superpowers:systematic-debugging` for the debugging sequence). The playbooks carry the *why, when, and rubric*; those skills carry a tactical *how*. Nothing here is required for the playbooks to read correctly — a missing skill degrades a pointer to a note.

If any skill here is renamed, retired, or replaced upstream, update this manifest first, then grep the playbooks for the old name. This file is the single point of coupling.

## Companion plugin: `superpowers`

| Playbook | Points at | What the playbook adds on top |
|---|---|---|
| `the-loop.md` | `superpowers:brainstorming`, `superpowers:writing-plans`, `superpowers:test-driven-development`, `superpowers:verification-before-completion` | Which tier of work earns which steps, first-conversation discipline, drift correction, cycle nesting |
| `plan-quality.md` | `superpowers:writing-plans` | The rubric for whether a plan is good enough to execute |
| `verification.md` | `superpowers:verification-before-completion` | Tests ≠ feature, environment-that-matters, verified-vs-shipped, health-check semantics |
| `parallel-agents.md` | `superpowers:dispatching-parallel-agents`, `superpowers:using-git-worktrees`, `superpowers:subagent-driven-development` | File-boundary topology, interface-first, merge points, isolation by coupling |

**Tested against: superpowers 7.0.2** (checked 2026-11-26). This line is a record, not an enforced pin. `install.sh` and `groundskeeper-doctor` both report when the installed version differs.

**Why it is recorded, and why nothing auto-updates it.** That plugin injects a block of instructions at the start of every session, in an emphatic register, telling the model that using its skills is not optional. That is real authority over every session on the machine, and each upstream release is a new version of it that nobody here has read. Under the rule in `audits.md` — a protection you have never probed is one you do not have — an auto-updating third-party instruction source is an unprobed trust boundary. So: updates happen when you ask for them (`install.sh --update-plugins`, or `claude plugin update superpowers@superpowers-marketplace`), you read the release notes first, and you bump the line above when you have.

**Where the two disagree, these playbooks win, and the engineer wins over both.** The companion's session-start block asks for its process skills before any response. `the-loop.md` sizes process to risk: trivial and routine work skips the brainstorm and the written plan, out loud. That plugin's own text says user instructions take precedence over its skills, and the instructions file that groundskeeper installs is a user instruction. When you skip one of its skills on those grounds, say so in a line.

To install or verify it manually:

```bash
claude plugin marketplace add obra/superpowers-marketplace
claude plugin install superpowers@superpowers-marketplace
claude plugin list   # probe — the belief isn't real until this shows it, with a version
```

## Skills shipped with groundskeeper

These ship in the same install as the playbooks, so they cannot drift apart from them by version — only by content, which is why each skill now points at its playbook instead of restating it.

| Playbook | Skill | The split |
|---|---|---|
| `retros.md` | `retrospective`, `retro-discipline` | Voice in the first; when and why in the second; the anatomy in the playbook |
| `the-loop.md` | `recite-and-grill`, `cycle-inception` | The skills are the executable checklists for two of the playbook's rules |
| `models-and-harnesses.md`, `model-calibration.md` | `two-model-loop` | The skill derives the seat and routes the roles |
| every other playbook with a skill | its skill | The skill says when to load the playbook and what order to work in; the rules live in the playbook only |

## Harness built-ins these playbooks now defer to

Earlier editions installed Anthropic's `example-skills` bundle for two of its skills. Both needs are now met by the harness itself, and the bundle brought about a dozen unrelated skills along, each costing description tokens in every session. It is no longer installed. What replaced what:

| Need | Was | Now |
|---|---|---|
| Verify the running app, not just the tests | `example-skills:webapp-testing` | The harness's `/run` (and `/verify` where the harness has one) |
| Write a skill after the third correction | `example-skills:skill-creator` | The harness's skill and plugin authoring tooling, plus an eval case |
| Review a diff cold | a second hand-rolled reviewer | `/code-review`, `/security-review` |
| Watch a PR's checks | the CI skill | `/steward` |

These are named as they exist in Claude Code on 2026-11-26. Other harnesses differ — see the layer table in `models-and-harnesses.md`, and probe before relying on a name.

## Update protocol

When a companion skill is renamed, or a new companion version is adopted:

1. Read the upstream release notes. Note anything that changes what is injected at session start.
2. Edit this file — the skill name in the table, and the tested-version line.
3. `grep -rn <old-name> claude-config/` — find every pointer.
4. Update `PLUGIN_DEPS` in `install.sh` to the same tested version.
5. Run the evals (`claude plugin eval ./claude-config --no-publish`) and compare with the previous run.
6. Commit with a message that names the upstream version.
