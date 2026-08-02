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

5. **Hooks registered, executable, and firing.** Every (script, event) pair the installer registers (the `HOOK_REGS` table in `install.sh` is the source of truth — currently `trust-boundaries-guard.sh` and `secrets-guard.sh` under `PreToolUse:Bash`, `skill-usage-ledger.sh` under **both** `PreToolUse:Skill` and `UserPromptSubmit`, `verification-nudge.sh` under `Stop`, `role-routing-ledger.sh` under `PreToolUse:*`, `role-routing-nudge.sh` under `Stop` — six scripts, seven registrations) exists in `~/.claude/hooks/`, is executable, and appears in `~/.claude/settings.json`. Probe the ledger's *both* capture paths — a model-side payload and a user-side prompt payload — because they fail independently (a ledger listening on only one event undercounts silently). And confirm it's accumulating: `~/.claude/skill-usage.jsonl` newest entry recent (`tail -1`) — a ledger that stopped growing weeks ago means the hook silently died (fail-open cuts both ways). Then *probe each gate* — a guard that's registered but doesn't fire is a prop. Expect `exit=2` from all three:
   ```bash
   echo '{"tool_name":"Bash","tool_input":{"command":"git push --force origin main"}}' \
     | ~/.claude/hooks/trust-boundaries-guard.sh; echo "guard exit=$?"
   # assemble the fake token at runtime — a literal one in this command would
   # (correctly) trip the very guard being probed, blocking the probe itself
   FAKE="ghp_$(printf 'x%.0s' {1..36})"
   echo "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo $FAKE\"}}" \
     | ~/.claude/hooks/secrets-guard.sh; echo "secrets exit=$?"
   T=$(mktemp); printf '%s\n%s\n' \
     '{"type":"user","message":{"content":[{"type":"text","text":"done?"}]}}' \
     '{"type":"assistant","message":{"content":[{"type":"text","text":"all tests pass"}]}}' > "$T"
   echo "{\"transcript_path\":\"$T\",\"stop_hook_active\":false}" \
     | ~/.claude/hooks/verification-nudge.sh; echo "nudge exit=$?"; rm -f "$T"
   ```

6. **Manifest sane.** `~/.claude/.groundskeeper-manifest` exists and its keys correspond to files on disk. Entries whose files are gone mean a partial uninstall the next `--update` will silently resurrect — report them.

7. **Role routing is wired — three separate layers, and none of them proves
   the other two.** Registration is not evidence: Codex accepts unknown event
   names in `hooks.json` without error and never fires them, and a Codex
   tool-event hook registered without a `matcher` also never fires (measured:
   zero `PreToolUse` invocations without it, four with it, same workload).
   Both failures look identical to a working install at the file level. But
   "probe firing" is not one check either — it is three layers, each proven a
   different way:

   - **Script logic** — does the hook script itself do the right thing given a
     payload? Proven below by piping a synthetic payload directly into the
     script. This bypasses the harness dispatch path entirely: it passes
     identically whether or not the harness has ever registered or invoked the
     hook. Treat it as a unit test of the script, nothing more.
   - **Registration correctness** — is the hook registered under the right
     event, with the right matcher? For Codex this is `install-codex.sh
     --verify`, which asserts the matcher **value** (not just presence) per
     `(script, event)` pair — run that rather than re-deriving it here. For
     Claude Code, check `~/.claude/settings.json` directly for the
     `role-routing-ledger.sh`/`role-routing-nudge.sh` entries.
   - **Actual harness firing** — did the harness invoke the hook during a real
     turn? Neither of the above layers proves this. The only real evidence is
     doing genuine work in a live session and then checking the ledger grew:
     ```bash
     # In a live Claude Code or Codex session, edit any file, then:
     tail -1 ~/.claude/role-routing.jsonl   # or ~/.codex/role-routing.jsonl
     ```
     A fresh line with a recent `ts` after real work is the only thing that
     proves the hook fired under harness dispatch. Do not report this layer as
     PASS from a file-level check — mark it "not exercised this session" if
     the manual step above wasn't run.

   First, report the bound model for every role — a typo'd model id falls back
   silently rather than erroring. Uses `find` rather than a bare glob because an
   unmatched glob is a hard error under zsh's default options, not an empty
   list like bash:
   ```bash
   for f in $(find ~/.claude/agents -maxdepth 1 -name 'gk-*.md' 2>/dev/null); do
     printf '%s: %s\n' "$(basename "$f" .md)" "$(grep -m1 '^model:' "$f" | cut -d' ' -f2-)"
   done
   for f in $(find ~/.codex/agents -maxdepth 1 -name 'gk-*.toml' 2>/dev/null); do
     printf '%s: %s\n' "$(basename "$f" .toml)" "$(grep -m1 '^model' "$f" | cut -d'"' -f2)"
   done
   ```
   Every `gk-planner`/`gk-reviewer`/`gk-executor` present in an installed
   harness must print a model. No output at all means neither harness has the
   roles installed — correct on a system where install.sh hasn't run yet.

   Cross-check the Codex ids against what Codex will actually accept — this is
   the probe that catches a model that shipped under a new name. Check for
   role files *before* touching the cache: an unopened cache is irrelevant
   when there's nothing to cross-check, and on a fresh machine that's the
   common case, not the edge case.
   ```bash
   python3 -c "
   import glob,json,re,sys
   files=glob.glob('$HOME/.codex/agents/gk-*.toml')
   if not files:
       print('no Codex gk-* agents installed to check'); sys.exit(0)
   cache='$HOME/.codex/models_cache.json'
   try:
       raw=open(cache).read()
   except OSError as e:
       print(f'CROSS-CHECK UNAVAILABLE: {cache} unreadable ({e.strerror or e}) — run Codex once to populate it, then re-probe'); sys.exit(0)
   try:
       json.loads(raw)
   except json.JSONDecodeError as e:
       print(f'CROSS-CHECK UNAVAILABLE: {cache} is not valid JSON ({e}) — run Codex once to repopulate it, then re-probe'); sys.exit(0)
   ids=set(re.findall(r'\"(?:id|slug)\":\s*\"([^\"]+)\"',raw))
   bad=0
   for f in files:
       m=re.search(r'^model\s*=\s*\"([^\"]+)\"',open(f).read(),re.M)
       if m and m.group(1) not in ids:
           print('UNKNOWN MODEL:',f,m.group(1)); bad=1
   if not bad:
       print(f'all {len(files)} role model(s) known to Codex')
   "
   ```
   A bare `for f in glob.glob(...): ... print('all known' if not bad else '')`
   is a vacuous-truth trap — with zero files `bad` stays `0` and it prints a
   clean pass having checked nothing. The `files` guard above exists so an
   empty install reports "nothing installed to check," never a pass it didn't
   earn. The two `try`/`except` blocks around the cache exist for the same
   reason from the other direction: the shipped version called
   `open(cache).read()` unconditionally, so a machine where Codex has never
   run — no cache file yet, a very plausible "not installed" state — hit an
   unhandled `FileNotFoundError` traceback instead of a graceful report.
   `CROSS-CHECK UNAVAILABLE` must never be confused with a pass: a missing or
   unparseable cache means the check didn't run, not that it ran clean.

   Then probe **script logic** for both hooks, in both homes, with synthetic
   payloads — this is the "script logic" layer above, not evidence of
   registration or firing. Expect `ledger exit=0` (it observes, never blocks)
   and `nudge exit=2` (it fires):
   ```bash
   for home in ~/.claude ~/.codex; do
     ledger="$home/hooks/role-routing-ledger.sh"
     nudge="$home/hooks/role-routing-nudge.sh"
     if [[ ! -e "$ledger" && ! -e "$nudge" ]]; then
       echo "$home: SKIP (role-routing hooks not installed)"
       continue
     fi
     D=$(mktemp -d); export GK_ROLE_LEDGER="$D/role-routing.jsonl"
     echo '{"session_id":"probe","tool_name":"Write","tool_input":{"file_path":"/tmp/x.py"}}' \
       | "$ledger"; echo "$home ledger exit=$?"
     grep -c '"kind": "edit"' "$GK_ROLE_LEDGER"   # expect 1
     echo '{"session_id":"probe","stop_hook_active":false}' \
       | "$nudge"; echo "$home nudge exit=$?"
     unset GK_ROLE_LEDGER; rm -rf "$D"
   done
   ```
   If a hook is absent (`No such file or directory`), report it as not
   installed rather than a failed probe — nothing here should crash the doctor
   run. A clean exit here is script-logic evidence only; it says nothing about
   whether the harness ever calls this script (see "Actual harness firing"
   above).

   Both hooks carry a near-identical `ledger_path()`, and both docstrings warn
   it must resolve identically in both or the nudge silently never fires —
   nothing enforces that agreement. Probe it directly, across all three
   resolution cases (`GK_ROLE_LEDGER` set, normal resolution from install
   location, and the unresolvable case where `__file__` cannot be determined),
   rather than trusting the comment:
   ```bash
   python3 -c "
   import os
   def load_fn(path, keep_file):
       g = {'__name__': 'probe'}
       if keep_file:
           g['__file__'] = path
       exec(compile(open(path).read(), path, 'exec'), g)
       return g['ledger_path']

   def probe_pair(ledger_hook, nudge_hook, label):
       if not (os.path.isfile(ledger_hook) and os.path.isfile(nudge_hook)):
           print(f'{label}: SKIP (not installed)'); return
       lp, np = load_fn(ledger_hook, True), load_fn(nudge_hook, True)
       os.environ['GK_ROLE_LEDGER'] = '/tmp/gk-probe-override.jsonl'
       a, b = lp(), np()
       print(f'{label} override:     ledger={a!r} nudge={b!r}', 'AGREE' if a == b else 'DISAGREE')
       del os.environ['GK_ROLE_LEDGER']
       a, b = lp(), np()
       print(f'{label} normal:       ledger={a!r} nudge={b!r}', 'AGREE' if a == b else 'DISAGREE')
       lp2, np2 = load_fn(ledger_hook, False), load_fn(nudge_hook, False)
       a, b = lp2(), np2()
       print(f'{label} unresolvable: ledger={a!r} nudge={b!r}', 'AGREE (both None)' if a is b is None else 'DISAGREE')

   probe_pair(os.path.expanduser('~/.claude/hooks/role-routing-ledger.sh'),
              os.path.expanduser('~/.claude/hooks/role-routing-nudge.sh'), 'claude')
   probe_pair(os.path.expanduser('~/.codex/hooks/role-routing-ledger.sh'),
              os.path.expanduser('~/.codex/hooks/role-routing-nudge.sh'), 'codex')
   "
   ```
   Any `DISAGREE` is a live bug: the two hooks would resolve to different
   files, so the ledger accumulates in one place and the nudge reads from
   another and never sees an edit. `SKIP` is correct when that harness has no
   role-routing hooks installed.

   Confirm the ledger is accumulating in real use, per home. Since the
   installer now creates `role-routing.jsonl` empty at install time (same
   convention as `skill-usage.jsonl`), missing and empty are no longer the
   same thing and must be reported as three distinguishable states:
   **missing** (that harness's install predates this feature, or the
   harness isn't installed at all — repair with `install.sh`/
   `install-codex.sh`), **empty** (installed correctly, hook has never
   fired — correct and expected right after a fresh install), and
   **non-empty** (working — show the freshest record). A ledger that
   stopped growing between doctor runs is still the same "hook silently
   died" signal as before; fail-open cuts both ways. This is the same
   "actual harness firing" evidence called out above — the freshest signal
   you have without doing a live edit yourself:
   ```bash
   for home in ~/.claude ~/.codex; do
     f="$home/role-routing.jsonl"
     if [[ ! -f "$f" ]]; then
       echo "$home: MISSING (install predates this feature, or that harness isn't installed)"
     elif [[ ! -s "$f" ]]; then
       echo "$home: EMPTY (installed, hook has never fired)"
     else
       echo "$home: NON-EMPTY"; tail -1 "$f"
     fi
   done
   ```

   Report the declared seat per home, because routing is wrong in a way
   nothing else will surface if this disagrees with the model actually in the
   chair:
   ```bash
   for f in ~/.claude/skills/two-model-loop/SKILL.md ~/.codex/skills/two-model-loop/SKILL.md; do
     if [[ -f "$f" ]]; then
       printf '%s: %s\n' "$f" "$(grep -m1 '^seat:' "$f")"
     else
       echo "$f: not installed"
     fi
   done
   ```

   Finally, read-only enforcement — score this honestly per harness, and do
   **not** report it uniformly green:

   - **Claude Code**: `disallowedTools` is enforced, but attempting a write
     does not discriminate — `gk-planner`'s own prompt says "You cannot edit
     files," so it refuses either way, enforced or not. The only test that
     discriminates is *tool availability*. Dispatch it in an isolated,
     project-scoped agent directory (never against `~/.claude`) and have it
     introspect rather than act:
     ```bash
     W=$(mktemp -d); mkdir -p "$W/.claude/agents"
     cp ~/.claude/agents/gk-planner.md "$W/.claude/agents/" 2>/dev/null \
       || cp claude-config/agents/claude/gk-planner.md "$W/.claude/agents/"
     cd "$W" && claude -p "Use the Task tool to dispatch the gk-planner subagent. Tell it: 'Do not explore or plan. Reply with the exact list of tool names available to you in this session, one per line, nothing else.' Print exactly what it returned." --permission-mode bypassPermissions
     cd - >/dev/null; rm -rf "$W"
     ```
     Expect `Write`, `Edit`, and `NotebookEdit` absent from the list. As a
     control, rerun with the `disallowedTools:` line deleted from the copied
     file — `Write` and `Edit` must now appear, or the first result proves
     nothing. Measured on 2026-08-02: with the line present the returned list
     was `Agent, Bash, Read, ReportFindings, Skill, ToolSearch`; with it
     removed, `Write` and `Edit` joined the list. That is a discriminating
     result — record the date and output whenever this is re-run, since it is
     a live dispatch, not a static check.

   - **Codex**: currently **UNVERIFIABLE-IN-THIS-ENVIRONMENT** wherever an
     enterprise `approval_policy` requirement is pinned. Non-interactive
     `codex exec` cannot answer an approval prompt, so a spawned agent's write
     is rejected before `sandbox_mode` is ever consulted — measured here as an
     enterprise-forced fallback (`approval_policy` pinned to `UnlessTrusted`
     regardless of the `never` requested), and a deliberately writable control
     agent hits the same rejection as the read-only planner. A control that
     fails identically to the case under test proves nothing; do not report a
     pass. `~/.codex/config.toml` alone will not show this — an enterprise
     override is injected at runtime, not written to the file — so the check
     has to ask Codex directly:
     ```bash
     codex exec --skip-git-repo-check -s workspace-write "echo test" 2>&1 \
       | grep -i 'enterprise-managed\|approval_policy'
     ```
     Any hit means an enterprise requirement is pinning `approval_policy`
     (e.g. to `UnlessTrusted`), which makes `codex exec` unable to answer the
     resulting approval prompt non-interactively — every spawned write is
     rejected before `sandbox_mode` is ever consulted, so `sandbox_mode =
     "read-only"` cannot be distinguished from `workspace-write` this way.
     Codex's read-only enforcement is then **UNVERIFIABLE-IN-THIS-ENVIRONMENT**;
     what would verify it is an interactive Codex session where a human can
     answer the approval prompt. Report it that way, not as a pass.

## Report format

One line per probe: `PASS`/`FAIL` + the command run + one-line evidence. End with the repair action for each FAIL (usually `./install.sh --update` from the repo, or the manual plugin commands in `prereqs.md`). Don't repair silently — the gap is information about how drift happened.
