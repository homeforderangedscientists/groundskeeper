# Backlog

Forward work that is not yet scheduled into a cycle. Shipped history lives in `retros/`.

## Validate and update the Codex install on a machine that has Codex

**Added:** 2026-11-27. **Why:** the third edition (3.0.0) was verified end to end only for the Claude Code plugin. The Codex side has never run against a real Codex: the installer passed 13/13 probes in an isolated temp home, and nothing else. The machine the edition was built on has no `codex` binary, so this has to happen elsewhere.

What to do, on a machine with a working Codex CLI:

1. Run `./install-codex.sh` (or `--update` over an older install), then `./install-codex.sh --verify`. Role files are install-once, so on an existing install compare `~/.codex/agents/gk-*.toml` with `claude-config/agents/codex/` and re-point by hand.
2. Run the doctor (`groundskeeper-doctor`, probe 7) and let Codex's own `models_cache.json` rule on the role ids. `gpt-6.2-astra` (planner, reviewer) and `gpt-6.2-sol` (executor) came from third-party write-ups and one vendor docs page. Confirm each id is known, on the newest generation offered, and on the rank intended; re-point by rank, never by bumping the number (`model-calibration.md`).
3. Parse the three TOML role files with a real TOML parser. They never have been.
4. Accept the hooks in a Codex session ("Hooks need review"), then prove each gate live: ask Codex to run a bare force push and watch it get blocked, and confirm `~/.codex/role-routing.jsonl` grows after a real edit. Registration is not evidence of firing.
5. Check that the installer's `hooks.json` merge leaves existing third-party registrations intact. The build machine's `~/.codex/hooks.json` is managed by another tool, which is the case the temp-home test never contained.
6. Run the cross-vendor review command in `two-model-loop` with the other CLI actually present. It was written without one.
7. Check read-only enforcement for `gk-planner` and `gk-reviewer`, or record it as unverifiable where an enterprise `approval_policy` is pinned (doctor probe 7 explains how to tell).
8. Decide whether `verification-nudge.sh` can be ported: capture a real Codex `Stop` payload and test the script against it before registering it.

Done when: the doctor's Codex probes are reported with command output from that machine, any id or installer fixes are pushed, and the README's Codex section and the retro's "not verified" list are updated to say what is now known.
