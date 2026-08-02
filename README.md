# Groundskeeper

The engineer + agent playbook — a field manual for partnering an engineer with a coding agent, distilled into rule-first playbooks and installable task-triggered skills. Written for Claude Code first, portable by design: the practice works with any capable model (Claude, GPT, GLM, Qwen) in any harness (Claude Code, Codex, opencode, Cursor) — see `playbooks/models-and-harnesses.md` for the translation layer.

## Install

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)"
```

The installer is **additive by default**: it never overwrites existing playbooks, skills, or CLAUDE.md content. Run it twice and the second run is a no-op except for new files upstream.

The installer also installs the marketplace plugins that complete the environment (via the `claude` CLI): [`superpowers`](https://github.com/obra/superpowers), which five playbooks layer on, and [`example-skills`](https://github.com/anthropics/skills) from Anthropic, which carries the recommended `webapp-testing` and `skill-creator` skills. Pass `--no-plugins` to skip that step; if the `claude` CLI isn't on PATH, the installer prints the manual commands and continues.

After installing, restart Claude Code. Then read `~/.claude/playbooks/INDEX.md` for the task-to-playbook map.

### Update to latest upstream

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)" _ --update
```

Update mode refreshes only the shipped files you haven't modified. The installer tracks each file's SHA256 at install time in `~/.claude/.groundskeeper-manifest`. On `--update`, for each shipped file:

- If your on-disk copy matches the recorded SHA (you haven't edited it) → refresh to upstream.
- If your on-disk copy differs (you edited it) → preserve your copy, report it.
- If the file is new upstream (not in your manifest) → install fresh.

Preserved files are listed explicitly at the end so you can decide whether to merge upstream changes manually or re-run with `--force`.

### Force overwrite (destructive)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)" _ --force
```

Force mode overwrites every shipped file regardless of local modifications. Use only when you want to discard your local changes and reset to upstream.

### Codex

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install-codex.sh)"
```

`install-codex.sh` targets `~/.codex/` and takes the same `--update` / `--force` modes, plus `--verify`. Both installers can run on the same machine: playbooks install once, to `~/.claude/playbooks/`, and both harnesses read them from there (it's a plain directory — nothing about that path requires Claude Code). Override with `PLAYBOOK_HOME=...` and the skills' playbook pointers are rewritten to match.

The layer mapping (the general version is in `playbooks/models-and-harnesses.md`):

| Layer | Claude Code | Codex |
|---|---|---|
| Playbooks | `~/.claude/playbooks/` | shared — same directory |
| Skills | `~/.claude/skills/` | `~/.codex/skills/` — same `SKILL.md` format |
| Instructions | `CLAUDE.md` block | `AGENTS.md`, same markers |
| Hooks | `settings.json` | `~/.codex/hooks.json` |

Two things do **not** port, and the installer says so rather than papering over them:

- **`verification-nudge.sh` is not installed.** Codex has no `Stop` event for it to fire on. A hook that can never fire is worse than an absent one, because you believe you're covered.
- **Hooks are inert until Codex trusts them.** Your first session after installing reports "Hooks need review"; until you accept, every guard is registered and dead. `--verify` reports trust state as *unknown* rather than passing — it's not a fact any file-level check can see. Prove the gate by asking Codex to run `git push -f` and watching it get blocked.

The guards read the payload shape rather than the tool name, so one script covers Claude Code's `Bash` and Codex's `shell` / `unified_exec`, argv form included.

Codex has no marketplace equivalent for the `superpowers` / `example-skills` plugins. `--with-plugin-skills` copies their skills out of your Claude Code install into `~/.codex/skills/` as a one-way copy — it won't track upstream.

## What it installs

**Playbooks** → `~/.claude/playbooks/` (17 field guides + 1 index + 1 prereq manifest):

- `mental-models.md`, `models-and-harnesses.md`, `model-calibration.md`, `workspace.md`, `memory-and-skills.md` — how to work with a coding agent
- `the-loop.md`, `plan-quality.md`, `verification.md`, `retros.md` — the core development cycle
- `trust-boundaries.md`, `diagnosis.md`, `failure-modes.md`, `parallel-agents.md` — when things go wrong
- `audits.md` — finding what nobody filed a bug about
- `pipeline-foundation.md`, `ci-and-release.md`, `deploy-and-health.md`, `devops-gotchas.md` — making the pipeline boring

**Skills** → `~/.claude/skills/`:

- `retrospective` — voice and narrative style for release retros
- `retro-discipline` — when to write a retro, the five-part anatomy, arc-not-tag batching
- `plan-quality-rubric` — quality gate for plans before execution (now with codebase-match and predicted-output checks)
- `verification-semantics` — what to verify (tests ≠ feature, the revert question, wire vs fixture, environment that matters, health checks)
- `parallel-agents-topology` — file-boundary ownership, merge points, wave pattern, two-stage review, report-only isolation
- `failure-modes-diagnosis` — seven failure shapes and the rescue protocol
- `diagnosis-lab` — build the diagnostic surface before the fix; read the trace before believing the issue
- `systematic-audit` — the seam-diffing audit fleet; claims downstream of code; probe the gate
- `trust-boundaries` — blast-radius matching, scoped authorization, secrets hygiene, investigate-don't-delete
- `memory-hygiene` — four memory types, probe-attached beliefs, third-correction promotion
- `groundskeeper-doctor` — probes the groundskeeper install itself (pointers resolve, plugins present, hooks fire)
- `recite-and-grill` — the intent-transfer gate: agent recites its model (full at inception, delta at re-scopes), human corrects, agent grills back
- `cycle-inception` — cycle-opening checklist at project/milestone altitude; includes the latch (no new cycle until the last retro exists)
- `devops-pipeline-foundation`, `devops-ci-and-release`, `devops-deploy-and-health`, `devops-gotchas`

**Hooks** → `~/.claude/hooks/`:

- `trust-boundaries-guard.sh` (PreToolUse) — hard-blocks the worst of the Irreversible blast-radius row (bare `git push --force`, remote-branch deletion, `rm -rf` on `/`/`~`/`.git`) so those are "can't" at the harness layer, not "shouldn't" at the prompt layer. `--force-with-lease` and ordinary `rm -rf` targets pass through.
- `secrets-guard.sh` (PreToolUse) — blocks commands containing literal credential tokens (GitHub/GitLab PATs, AWS key ids, Anthropic/OpenAI keys, Slack tokens, private-key material). Env-var indirection passes; that's the pattern it pushes toward. High precision over recall — a guard that cries wolf gets disabled.
- `verification-nudge.sh` (Stop) — when a reply claims something works/passes/succeeded in a turn where *no tool ran at all*, nudges once: run the verifying command or restate the claim as unverified. Evidence before assertions, enforced for the loudest case only; it never fires twice in a row and never judges evidence quality.
- `skill-usage-ledger.sh` (PreToolUse: Skill **and** UserPromptSubmit) — appends one JSONL line per skill firing to `~/.claude/skill-usage.jsonl` (name, timestamp, source, project, session — never args or content). Registered under two events because skills fire through two disjoint paths: model-initiated invocations go through the Skill tool, but user `/name` invocations are expanded directly by the harness and never touch it. Feeds the prune-what-never-fires pass at edition time; observation never blocks.

Hook scripts are manifest-tracked like any shipped file; each registration in `~/.claude/settings.json` is added once if absent and never rewritten — `settings.json` stays your file.

**CLAUDE.md block** → appended to `~/.claude/CLAUDE.md` between marker lines. On `--update`, the block is refreshed if you haven't edited it; preserved if you have.

## Plugin dependencies

Five playbooks (`the-loop`, `plan-quality`, `verification`, `retros`, `parallel-agents`) layer on top of the [`superpowers`](https://github.com/obra/superpowers) plugin — they carry the *why, when, and rubric* that sits on top of the tactical *how* the plugin's skills enforce. The installer installs it automatically from `obra/superpowers-marketplace` (and refreshes it on `--update`). If you skipped it with `--no-plugins` or the `claude` CLI wasn't available, those playbooks still read standalone, but the Prereq pointers will degrade to notes. See `~/.claude/playbooks/prereqs.md` after install.

The installer also brings in Anthropic's [`example-skills`](https://github.com/anthropics/skills) bundle (from the `anthropic-agent-skills` marketplace) as a recommended companion. Two of its skills serve playbook rules directly: `webapp-testing` (verify the running app, not just the tests — `verification.md`) and `skill-creator` (write a skill after the third correction — `memory-and-skills.md`); `mcp-builder` and `frontend-design` ride along usefully. Upstream ships the bundle as a single plugin, so the rest of its example skills (canvas design, Slack GIFs, etc.) come with it — disable any you don't want with `claude plugin` or `/plugin`.

## Override config

The installer honors these env vars:

- `GROUNDSKEEPER_REPO` — repo URL (default: upstream)
- `GROUNDSKEEPER_BRANCH` — branch (default: `main`)
- `CLAUDE_DIR` — install target (default: `$HOME/.claude`)

To preview the install against a scratch directory:

```bash
CLAUDE_DIR=/tmp/groundskeeper-preview ./install.sh --no-plugins
```

Use `--no-plugins` when previewing: `CLAUDE_DIR` redirects only the file payload, while plugin installs go through the `claude` CLI and land in your real Claude Code config.

## Refreshing or removing

Three ways to refresh, from safest to most destructive:

1. **`./install.sh --update`** — refresh files you haven't modified; preserve files you have. The normal update path. Requires the `.groundskeeper-manifest` file to know what "unmodified" means, which the installer writes on first install.
2. **Delete then re-run** — `rm ~/.claude/playbooks/verification.md` then re-run `./install.sh`. Reinstalls just the file you removed. Useful for a targeted reset without `--force`.
3. **`./install.sh --force`** — overwrite every shipped file. Destructive. Use when you want to reset to upstream and discard local edits.

To uninstall, delete `~/.claude/playbooks/`, remove the installed skills from `~/.claude/skills/`, delete `~/.claude/hooks/trust-boundaries-guard.sh` and its `PreToolUse` entry in `~/.claude/settings.json`, delete the marker block in `~/.claude/CLAUDE.md`, and remove `~/.claude/.groundskeeper-manifest`. There is no automated uninstall by design — removal should be deliberate.

## Repo layout

```
groundskeeper/
├── install.sh                           # homebrew-style installer
├── claude-config/                       # install payload (everything here ships)
│   ├── CLAUDE.md.fragment                    # appended to ~/.claude/CLAUDE.md
│   ├── playbooks/                            # rule-first extracts (installed)
│   │   ├── INDEX.md                          # task-to-playbook map
│   │   ├── prereqs.md                        # plugin/skill dependency manifest
│   │   └── *.md                              # 18 playbooks
│   ├── skills/                               # thin skill wrappers (installed)
│   │   └── */SKILL.md
│   └── hooks/                                # harness-enforced non-negotiables (installed)
│       └── *.sh                              # trust-boundaries-guard, secrets-guard, verification-nudge
├── docs/                                # human-readable narrative docs
│   ├── engineer-agent-playbook-v2.md         # the full narrative playbook (second edition)
│   ├── engineer-agent-playbook-portable.md   # first edition (superseded, kept for reference)
│   └── DEVOPS-PLAYBOOK-portable.md           # the full DevOps playbook
└── retros/                              # release retrospectives
```

## License

See individual files. The playbook content is Seth's field notes; the installer is offered as-is for anyone who finds it useful.
