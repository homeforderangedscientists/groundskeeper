---
name: groundskeeper-doctor
description: Probe the groundskeeper install itself — playbooks present, skill-to-playbook pointers resolving, plugin dependencies actually installed, CLAUDE.md block current, hooks registered. Use after an install or update, when a skill points at a missing playbook, when behavior suggests a stale config, or on the audit calendar. Run the probes; report evidence, not beliefs.
user-invocable: true
allowed-tools: Read, Grep, Glob, Bash
---

# Groundskeeper Doctor

Probe the install; don't trust it. A playbook system that preaches "a belief you've never probed is a hypothesis" gets audited by its own rule. Run every probe below, paste the output, and report PASS/FAIL per check — a claim without the command output is a finding, not a pass.

## The probes

1. **Playbooks present.** `ls ~/.claude/playbooks/*.md | wc -l` and compare against the shipped list in `~/.claude/playbooks/INDEX.md`. Every playbook INDEX routes to must exist.

2. **Skill pointers resolve.** Every installed skill that says "Load `~/.claude/playbooks/X.md`" must point at a file that exists:
   ```bash
   grep -ho 'playbooks/[a-z-]*\.md' ~/.claude/skills/*/SKILL.md | sort -u | \
     while read -r p; do [ -f ~/.claude/"$p" ] || echo "MISSING: $p"; done
   ```
   Silence is a pass; any `MISSING:` line is the install-drift failure mode this skill exists to catch.

3. **Plugin dependencies installed.** `claude plugin list` must show every plugin in the dependency table of `~/.claude/playbooks/prereqs.md` (currently `superpowers`, `example-skills`) as enabled. "The installer ran" is not evidence; this output is.

4. **CLAUDE.md block current.** The block between the groundskeeper markers in `~/.claude/CLAUDE.md` should match the shipped fragment. If a local checkout of the repo exists, diff against `claude-config/CLAUDE.md.fragment`; otherwise check `~/.claude/.groundskeeper-manifest` has a `CLAUDE.md.block` entry and flag if the file's marker block was hand-edited since (mismatch is fine if deliberate — report it, don't "fix" it).

5. **Hooks registered and executable.** `~/.claude/hooks/trust-boundaries-guard.sh` exists, is executable, and appears in the `PreToolUse` hooks of `~/.claude/settings.json`. Then *probe the gate* — feed it a should-block command and confirm it blocks:
   ```bash
   echo '{"tool_name":"Bash","tool_input":{"command":"git push --force origin main"}}' \
     | ~/.claude/hooks/trust-boundaries-guard.sh; echo "exit=$?"
   ```
   Expect `exit=2`. A guard that's registered but doesn't fire is a prop.

6. **Manifest sane.** `~/.claude/.groundskeeper-manifest` exists and its keys correspond to files on disk. Entries whose files are gone mean a partial uninstall the next `--update` will silently resurrect — report them.

## Report format

One line per probe: `PASS`/`FAIL` + the command run + one-line evidence. End with the repair action for each FAIL (usually `./install.sh --update` from the repo, or the manual plugin commands in `prereqs.md`). Don't repair silently — the gap is information about how drift happened.
