# Groundskeeper

The engineer + agent playbook — a field manual for partnering an engineer with a coding agent, as rule-first playbooks, task-triggered skills, role-bound agents, and guard hooks. Written for Claude Code first, portable by design: see `claude-config/playbooks/models-and-harnesses.md` for the translation layer.

Two kinds of rule run through all of it. **Evidence rules** — verify before claiming, probe what you believe, confirm before the irreversible, write the retro — hold at every task size and every model tier. **Pacing rules** — how much brainstorming, planning, and step-splitting a task gets — scale with the task's risk and the model doing it, and are re-measured when the model changes.

## Install

### Claude Code — as a plugin (preferred)

```bash
claude plugin marketplace add homeforderangedscientists/groundskeeper
claude plugin install groundskeeper@groundskeeper
```

Or, in one step, from inside Claude Code: `/plugin install groundskeeper --marketplace homeforderangedscientists/groundskeeper`.

The plugin carries the skills (namespaced `groundskeeper:*`), the three role agents, the hooks, the playbooks, the audit workflow script, and the eval suite. Update with `claude plugin update groundskeeper@groundskeeper`; remove with `claude plugin uninstall groundskeeper@groundskeeper`. Nothing is written to your `settings.json` or `CLAUDE.md`: hooks register from the plugin, and the always-on rules arrive through a `SessionStart` hook.

Then install the companion plugin if you want it (see [Companion plugin](#companion-plugin)), restart Claude Code, and run `/groundskeeper:groundskeeper-doctor`.

### Claude Code — by copying files (fallback)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)"
```

For machines where plugins are unavailable or unwanted. It copies the same payload into `~/.claude/`, registers hooks in `settings.json`, and splices the always-on rules into `~/.claude/CLAUDE.md` between marker lines. It is additive by default and tracks each file's SHA256 in `~/.claude/.groundskeeper-manifest`:

| Mode | What it does |
|---|---|
| *(default)* | Installs missing files; never overwrites |
| `--update` | Refreshes files you have not modified; keeps and lists the ones you have. Role files are never refreshed, because they hold your model bindings |
| `--force` | Overwrites every shipped file. Destructive |
| `--uninstall` | Removes unmodified files this script installed, its hook registrations (after backing up `settings.json`), and the `CLAUDE.md` block. Edited files are kept and listed; add `--force` to remove those too. Ledgers are never removed |

**Use one form, not both** — the same skills would load twice. To move from a copy-install to the plugin, run `./install.sh --uninstall` first. `groundskeeper-doctor` reports a stacked install as a failure.

**If you are updating a copy-install from before 2026-11:** role files are install-once, so `--update` will leave your old model bindings in place. Compare them with `claude-config/agents/` and re-point by hand (the executor moved to `sonnet`; the Codex roles moved a model generation).

### Codex

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install-codex.sh)"
```

`install-codex.sh` targets `~/.codex/` and takes `--update`, `--force`, and `--verify`. Playbooks install to `~/.claude/playbooks/` by default (a plain directory; nothing about it requires Claude Code) — override with `PLAYBOOK_HOME=...`.

| Layer | Claude Code | Codex |
|---|---|---|
| Playbooks | in the plugin, or `~/.claude/playbooks/` | `$PLAYBOOK_HOME/playbooks/` |
| Skills | `groundskeeper:*`, or `~/.claude/skills/` | `~/.codex/skills/` — same `SKILL.md` format |
| Roles | `agents/gk-*.md` | `~/.codex/agents/gk-*.toml` |
| Always-on rules | `SessionStart` hook, or a `CLAUDE.md` block | `AGENTS.md` block |
| Hooks | plugin `hooks.json`, or `settings.json` | `~/.codex/hooks.json` |

Two things do **not** port, and the installer says so rather than papering over them:

- **`verification-nudge.sh` is not installed.** It has not been ported and verified against Codex's `Stop` payload. A hook that can never fire is worse than an absent one, because you believe you are covered.
- **Hooks are inert until Codex trusts them.** Your first session after installing reports "Hooks need review"; until you accept, every guard is registered and dead. `--verify` reports trust state as *unknown* rather than passing. Prove the gate by asking Codex to run `git push -f` and watching it get blocked.

Codex has its own plugin format as of mid-2026. Groundskeeper does not ship one yet: it has not been tested, and this repo does not publish what it has not probed.

## What is in it

**Playbooks** (`claude-config/playbooks/`, 19 plus an index and a dependency manifest):

- `mental-models.md`, `models-and-harnesses.md`, `model-calibration.md`, `workspace.md`, `memory-and-skills.md` — how to work with a coding agent, and what to change when the model does
- `the-loop.md`, `plan-quality.md`, `verification.md`, `retros.md` — the development cycle, weighted by risk
- `trust-boundaries.md`, `diagnosis.md`, `failure-modes.md`, `parallel-agents.md` — authority, debugging, recovery, fan-out
- `audits.md` — finding what nobody filed a bug about
- `agent-access.md` — giving an agent a door into an app you run (MCP + OAuth)
- `pipeline-foundation.md`, `ci-and-release.md`, `deploy-and-health.md`, `devops-gotchas.md` — making the pipeline boring

**Skills** (`claude-config/skills/`). Each says when to load its playbook and what order to work in, and the playbook is the authority. Most skills restate nothing; a few (`trust-boundaries`, `verification-semantics`, `parallel-agents-topology`) keep a short checklist of their own, which is the one place the two can still drift.

- `verification-semantics`, `systematic-audit`, `trust-boundaries`, `diagnosis-lab`, `failure-modes-diagnosis` — the evidence side
- `two-model-loop`, `plan-quality-rubric`, `parallel-agents-topology` — routing and planning for consequential work
- `recite-and-grill`, `cycle-inception`, `retro-discipline`, `retrospective`, `memory-hygiene` — opening and closing a cycle
- `devops-pipeline-foundation`, `devops-ci-and-release`, `devops-deploy-and-health`, `devops-gotchas`
- `agent-access` — building or switching on MCP + OAuth access for an agent
- `groundskeeper-doctor` — probes the install itself

**Role agents** (`claude-config/agents/`): `gk-planner` and `gk-reviewer` on the planner tier and read-only by construction; `gk-executor` on an executor tier. The `two-model-loop` skill works out which seat the main session is in and routes accordingly. Re-point a role by editing its `model` line — and when a vendor ships a new generation, re-check what each tier name *means* before bumping a number (`model-calibration.md`).

**Hooks** (`claude-config/hooks/`):

- `trust-boundaries-guard.sh` (PreToolUse) — hard-blocks bare `git push --force`, remote-branch deletion, and `rm -rf` on `/`, `~`, or `.git`. `--force-with-lease` and ordinary targets pass.
- `secrets-guard.sh` (PreToolUse) — blocks commands containing literal credential tokens. Env-var indirection passes; that is the pattern it pushes toward.
- `verification-nudge.sh` (Stop) — when a reply claims something works in a turn where no tool ran at all, nudges once.
- `role-routing-ledger.sh` / `role-routing-nudge.sh` — record edits (as a hash of the path) and reviews per session, and nudge once when a session has edited several distinct files with no independent review of any kind. `GK_REVIEW_MIN_FILES` sets "several" (default 4).
- `skill-usage-ledger.sh` — one line per skill firing to `~/.claude/skill-usage.jsonl` (name, time, source, project; never arguments or content).
- `session-context.sh` (SessionStart, plugin installs only) — delivers the always-on rules.

**A workflow script** (`claude-config/workflows/audit-fleet.js`): the seam-diffing audit fleet as a saved workflow — four report-only auditors, then a challenge pass on each finding. It has been syntax-checked and has not yet been run end to end; its header says so.

**An eval suite** (`claude-config/evals/`): cases that run with the plugin and without it, to answer whether a skill changes anything. `claude plugin eval ./claude-config --no-publish`. See `claude-config/evals/README.md` for how to read the result and what the first run showed.

## Companion plugin

Four playbooks point at skills from [`superpowers`](https://github.com/obra/superpowers) for running a loop step at full weight. It is optional: without it those pointers degrade to notes.

It is deliberately **not** auto-updated. That plugin injects instructions into every session, so a new upstream version is new third-party instruction with that authority. `claude-config/playbooks/prereqs.md` records the version these playbooks were last checked against (7.0.2), `install.sh` installs it if absent and reports when your version differs, and `--update-plugins` updates it when you decide to. Where it and these playbooks disagree about how much process a task needs, the playbooks' risk tiers apply, and your own instructions override both.

Earlier editions also installed Anthropic's `example-skills` bundle. It is no longer installed; `prereqs.md` lists which harness built-ins replaced the two skills that mattered.

## For the engineer

The agent-facing rules are short on purpose. Your half of the practice — brief like a colleague who just walked in, correct drift in message 2 and not message 50, never accept "tests pass" as prose, and check for your own antecedent before blaming the model — is in `mental-models.md`, `the-loop.md`, and the closing section of `failure-modes.md`, and at length in `docs/`.

## Developing

```bash
claude plugin validate .                      # marketplace + plugin manifests
claude --plugin-dir ./claude-config           # load the working copy for one session
claude plugin eval ./claude-config --no-publish --runs 1
CLAUDE_DIR=/tmp/gk-preview ./install.sh --no-plugins   # copy-install into a scratch dir (mkdir it first)
```

Never test an installer against your live `~/.claude` or `~/.codex`. Both installers honor `GROUNDSKEEPER_REPO`, `GROUNDSKEEPER_BRANCH`, and their target-directory variable (`CLAUDE_DIR`, `CODEX_DIR`).

## Repo layout

```
groundskeeper/
├── .claude-plugin/marketplace.json      # this repo as a one-plugin marketplace
├── claude-config/                       # the plugin, and the installers' payload
│   ├── .claude-plugin/plugin.json
│   ├── CLAUDE.md.fragment               # the always-on rules
│   ├── playbooks/                       # the rules
│   ├── skills/*/SKILL.md                # when to load which playbook, and run sheets
│   ├── agents/gk-*.md                   # Claude Code roles
│   ├── agents/codex/gk-*.toml           # Codex roles
│   ├── hooks/                           # hook scripts + hooks.json
│   ├── workflows/audit-fleet.js
│   └── evals/                           # with/without cases
├── install.sh                           # copy-install for Claude Code (fallback)
├── install-codex.sh                     # copy-install for Codex
├── docs/                                # narrative editions (history) and design docs
└── retros/                              # one per cycle
```

## License

See individual files. The playbook content is Seth's field notes; the installers are offered as-is for anyone who finds them useful.
