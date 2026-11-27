---
name: groundskeeper-doctor
description: Probe the groundskeeper install itself — which install form is live, playbook pointers resolving, hooks registered and actually blocking, role models current and on the intended tier, companion plugin version, whether the skills have ever been measured. Use after an install or update, after a model generation changes, when behavior suggests stale config, or on the audit calendar.
user-invocable: true
allowed-tools: Read, Grep, Glob, Bash
---

# Groundskeeper Doctor

Probe the install; don't trust it. A playbook system that preaches "a belief you've never probed is a hypothesis" gets audited by its own rule. Run every probe below, paste the output, and report PASS/FAIL per check — a claim without the command output is a finding, not a pass.

## Step 0 — which install is this?

Groundskeeper installs three ways, and the probes need to know which one they are looking at. This skill was loaded from an install whose root is:

```bash
GK_HOME="${CLAUDE_PLUGIN_ROOT}"
GK_PLAYBOOKS="${CLAUDE_PLUGIN_ROOT}/playbooks/"
GK_HOME="${GK_HOME/#\~/$HOME}"; GK_PLAYBOOKS="${GK_PLAYBOOKS/#\~/$HOME}"
echo "root: $GK_HOME"; echo "playbooks: $GK_PLAYBOOKS"
if [[ -f "$GK_HOME/.claude-plugin/plugin.json" ]]; then echo "form: Claude Code plugin"
elif [[ -f "$GK_HOME/.groundskeeper-manifest" ]]; then echo "form: copy-install (install.sh or install-codex.sh)"
else echo "form: UNKNOWN — neither a plugin manifest nor an installer manifest at the root"; fi
```

(Those two paths are filled in by the harness for a plugin, and by the installer for a copy-install. If either still shows a literal dollar-brace token, the install did not resolve its pointers: that is the first FAIL.)

**Shell state does not carry between tool calls.** Each probe below runs in a fresh shell, so `GK_HOME` and `GK_PLAYBOOKS` from the block above are gone by the time the next one starts — and several probes would then pass silently on an empty path. Begin every probe's command with the first three lines of the block above and `export GK_HOME GK_PLAYBOOKS`. The probes that depend on them start with a guard that fails loudly if you forget.

Then check the forms are not stacked. Two installs of the same skills load twice and disagree after the next update:

```bash
claude plugin list 2>/dev/null | grep -q 'groundskeeper@' && echo "plugin: installed" || echo "plugin: not installed"
[[ -f ~/.claude/.groundskeeper-manifest ]] && echo "copy-install in ~/.claude: present" || echo "copy-install in ~/.claude: absent"
```

Both present is a FAIL. The repair is `./install.sh --uninstall` (it removes only unmodified files it installed, and lists the rest).

## The probes

1. **Playbooks present.** `ls "$GK_PLAYBOOKS"*.md | wc -l`, compared against the list in `"$GK_PLAYBOOKS"INDEX.md`. Every playbook INDEX routes to must exist.

2. **Skill pointers resolve.** Every skill that points at a playbook must point at a file that exists:
   ```bash
   : "${GK_HOME:?set GK_HOME first (step 0)}" "${GK_PLAYBOOKS:?set GK_PLAYBOOKS first (step 0)}"
   grep -ho 'playbooks/[a-z-]*\.md' "$GK_HOME"/skills/*/SKILL.md | sort -u | \
     while read -r p; do [ -f "$GK_PLAYBOOKS${p#playbooks/}" ] || echo "MISSING: $p"; done
   ```
   Silence is a pass; any `MISSING:` line is the install-drift failure this skill exists to catch.

3. **Companion plugin, and which version.** `claude plugin list` must show `superpowers` enabled (four playbooks point at its skills). Then compare its version with the one recorded as tested in `"$GK_PLAYBOOKS"prereqs.md`. A mismatch is not a failure; it is a finding: that plugin injects instructions into every session, so a version nobody here has read is third-party instruction running with that authority. Report the two versions and say whether its release notes have been read.

4. **Always-on rules are being delivered — once.**
   - *Plugin:* the `SessionStart` hook prints them. Run it and check it produces the fragment with a real path in it:
     ```bash
     CLAUDE_PLUGIN_ROOT="$GK_HOME" "$GK_HOME/hooks/session-context.sh" | grep -n 'Playbooks:'
     ```
   - *Copy-install:* the block between the groundskeeper markers in `~/.claude/CLAUDE.md` (or `~/.codex/AGENTS.md`). The manifest's `CLAUDE.md.block` entry records what was installed; a hand-edited block is fine if deliberate — report it, don't "fix" it.
   - Either way, the same rules must not also be arriving by the other route.

5. **Hooks registered, executable, and firing.** Where the registrations live depends on the form: `"$GK_HOME/hooks/hooks.json"` for a plugin, `~/.claude/settings.json` for a Claude Code copy-install, `~/.codex/hooks.json` for Codex. The expected set for Claude Code is `trust-boundaries-guard.sh` and `secrets-guard.sh` under `PreToolUse:Bash`, `skill-usage-ledger.sh` under **both** `PreToolUse:Skill` and `UserPromptSubmit`, `verification-nudge.sh` under `Stop`, `role-routing-ledger.sh` under `PreToolUse:*`, `role-routing-nudge.sh` under `Stop` (a plugin adds `session-context.sh` under `SessionStart`). Check each script exists and is executable, then *probe each gate* — a guard that is registered but does not fire is a prop. Expect `exit=2` from all three:
   ```bash
   : "${GK_HOME:?set GK_HOME first (step 0)}"
   echo '{"tool_name":"Bash","tool_input":{"command":"git push --force origin main"}}' \
     | "$GK_HOME/hooks/trust-boundaries-guard.sh"; echo "guard exit=$?"
   # assemble the fake token at runtime — a literal one in this command would
   # (correctly) trip the very guard being probed, blocking the probe itself
   FAKE="ghp_$(printf 'x%.0s' {1..36})"
   echo "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo $FAKE\"}}" \
     | "$GK_HOME/hooks/secrets-guard.sh"; echo "secrets exit=$?"
   T=$(mktemp); printf '%s\n%s\n' \
     '{"type":"user","message":{"content":[{"type":"text","text":"done?"}]}}' \
     '{"type":"assistant","message":{"content":[{"type":"text","text":"all tests pass"}]}}' > "$T"
   echo "{\"transcript_path\":\"$T\",\"stop_hook_active\":false}" \
     | "$GK_HOME/hooks/verification-nudge.sh"; echo "nudge exit=$?"; rm -f "$T"
   ```
   (Codex does not install `verification-nudge.sh`; report that line as not installed there, not as a failure.) Then confirm the skill ledger is accumulating: `tail -1 ~/.claude/skill-usage.jsonl` should be recent. Report its date range and row count along with it — a ledger with a handful of rows is installed and working, and is not yet evidence about which skills earn their place. Probe *both* capture paths (a model-side `Skill` payload and a user-side `/name` prompt payload); they fail independently.

6. **Manifest sane** *(copy-installs only)*. `.groundskeeper-manifest` exists and its keys correspond to files on disk. Entries whose files are gone mean a partial uninstall the next `--update` will silently resurrect — report them.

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
   list like bash. A user-level copy in `~/.claude/agents/` overrides the
   plugin's file under the bare role name, so list both and say which is live:
   ```bash
   for f in $(find ~/.claude/agents "$GK_HOME/agents" -maxdepth 1 -name 'gk-*.md' 2>/dev/null | sort -u); do
     printf '%s: %s  (%s)\n' "$(basename "$f" .md)" "$(grep -m1 '^model:' "$f" | cut -d' ' -f2-)" "$f"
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

   **A valid id can still be the wrong one.** The cross-check above catches an
   id Codex does not know. It cannot catch the failure that actually happened
   to this install: every id resolved, and every role was a generation behind,
   on a tier whose name the vendor had reused for a lower rank. So also ask
   whether each role is on the newest generation the harness offers:
   ```bash
   python3 -c "
   import glob,re,sys
   cache='$HOME/.codex/models_cache.json'
   files=glob.glob('$HOME/.codex/agents/gk-*.toml')
   if not files: print('no Codex gk-* agents installed to check'); sys.exit(0)
   try: raw=open(cache).read()
   except OSError as e: print(f'FRESHNESS CHECK UNAVAILABLE: {cache} unreadable — run Codex once, then re-probe'); sys.exit(0)
   ver=lambda s: tuple(int(x) for x in re.search(r'gpt-(\d+)(?:\.(\d+))?',s).groups(default='0')) if re.search(r'gpt-(\d+)',s) else None
   known=[v for v in map(ver,set(re.findall(r'\"(?:id|slug)\":\s*\"([^\"]+)\"',raw))) if v]
   if not known: print('FRESHNESS CHECK UNAVAILABLE: no versioned ids in the cache'); sys.exit(0)
   newest=max(known); stale=0
   for f in sorted(files):
       m=re.search(r'^model\s*=\s*\"([^\"]+)\"',open(f).read(),re.M)
       v=ver(m.group(1)) if m else None
       if v and v<newest: print('STALE GENERATION:',f,m.group(1),'— newest offered is gpt-%d.%d'%newest); stale=1
   if not stale: print(f'all {len(files)} role(s) on the newest generation offered (gpt-%d.%d)'%newest)
   "
   ```
   Any `STALE GENERATION` line means: open the vendor's current model page,
   find out which name is the top tier *now*, and re-point by rank, not by
   bumping the number (`model-calibration.md`, the upgrade move). For Claude
   Code the role files use aliases (`fable`, `opus`, `sonnet`, `haiku`) that
   track the current generation, so the same check there is: is the alias
   still the tier you meant? A full dated id in a Claude role file is a pin,
   and gets the same question.

   Then probe **script logic** for both hooks, in both homes, with synthetic
   payloads — this is the "script logic" layer above, not evidence of
   registration or firing. Expect `ledger exit=0` (it observes, never blocks)
   and `nudge exit=2` (it fires). The nudge only fires once a session has
   edited `GK_REVIEW_MIN_FILES` distinct files (default 4), so the probe sets
   the threshold to 1; then it records a review and expects the nudge to go
   quiet (`exit=0`) — the half of the behaviour a fire-only probe never tests:
   ```bash
   : "${GK_HOME:?set GK_HOME first (step 0)}"
   for home in "$GK_HOME" ~/.claude ~/.codex; do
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
       | GK_REVIEW_MIN_FILES=1 "$nudge" 2>/dev/null; echo "$home nudge exit=$? (expect 2)"
     echo '{"session_id":"probe","stop_hook_active":false}' \
       | "$nudge" 2>/dev/null; echo "$home nudge below default threshold exit=$? (expect 0)"
     echo '{"session_id":"probe","tool_name":"Agent","tool_input":{"subagent_type":"gk-reviewer"}}' \
       | "$ledger"
     echo '{"session_id":"probe","stop_hook_active":false}' \
       | GK_REVIEW_MIN_FILES=1 "$nudge" 2>/dev/null; echo "$home nudge after review exit=$? (expect 0)"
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
   nothing enforces that agreement. Probe it directly, across all four
   resolution cases (`GK_ROLE_LEDGER` set, `CLAUDE_PLUGIN_DATA` set as it is
   for a plugin, normal resolution from install location, and the
   unresolvable case where `__file__` cannot be determined),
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
       os.environ['CLAUDE_PLUGIN_DATA'] = '/tmp/gk-probe-plugin-data'
       a, b = lp(), np()
       print(f'{label} plugin-data:  ledger={a!r} nudge={b!r}', 'AGREE' if a == b else 'DISAGREE')
       del os.environ['CLAUDE_PLUGIN_DATA']
       a, b = lp(), np()
       print(f'{label} normal:       ledger={a!r} nudge={b!r}', 'AGREE' if a == b else 'DISAGREE')
       lp2, np2 = load_fn(ledger_hook, False), load_fn(nudge_hook, False)
       a, b = lp2(), np2()
       print(f'{label} unresolvable: ledger={a!r} nudge={b!r}', 'AGREE (both None)' if a is b is None else 'DISAGREE')

   root = os.environ.get('GK_HOME', '')
   if root:
       probe_pair(os.path.join(root, 'hooks/role-routing-ledger.sh'),
                  os.path.join(root, 'hooks/role-routing-nudge.sh'), 'this-install')
   probe_pair(os.path.expanduser('~/.claude/hooks/role-routing-ledger.sh'),
              os.path.expanduser('~/.claude/hooks/role-routing-nudge.sh'), 'claude')
   probe_pair(os.path.expanduser('~/.codex/hooks/role-routing-ledger.sh'),
              os.path.expanduser('~/.codex/hooks/role-routing-nudge.sh'), 'codex')
   "
   ```
   (Run it with `GK_HOME` exported so the install this skill came from is
   covered.) Any `DISAGREE` is a live bug: the two hooks would resolve to different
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
   # A plugin keeps its ledger in the plugin data dir, which survives updates.
   # `find`, not a bare glob: an unmatched glob is a hard error under zsh.
   for home in $(find ~/.claude/plugins/data -maxdepth 1 -name 'groundskeeper*' 2>/dev/null) ~/.claude ~/.codex; do
     [[ -d "$home" ]] || continue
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

   Report the seat each harness is actually in. The seat used to be a line
   in the `two-model-loop` skill's frontmatter; a declared seat went stale the
   day the default model changed, so it is now derived, and the doctor derives
   it the same way — from the model in the chair and the planner's binding:
   ```bash
   python3 -c "
   import json,os,re
   def first(paths):
       for p in paths:
           p=os.path.expanduser(p)
           if os.path.isfile(p): return p
   # Claude Code
   chair=None
   try: chair=json.load(open(os.path.expanduser('~/.claude/settings.json'))).get('model')
   except Exception: pass
   f=first(['~/.claude/agents/gk-planner.md', os.path.join(os.environ.get('GK_HOME',''),'agents/gk-planner.md')])
   bound=re.search(r'^model:\s*(\S+)',open(f).read(),re.M).group(1) if f else None
   if bound:
       seat='planner' if chair and bound.lower() in chair.lower() else 'executor' if chair else 'unknown (no default model set; the session decides)'
       print(f'claude: default model={chair!r} gk-planner={bound!r} -> {seat} seat')
   else: print('claude: gk-planner not installed')
   # Codex
   cfg=os.path.expanduser('~/.codex/config.toml'); f=first(['~/.codex/agents/gk-planner.toml'])
   chair=None
   if os.path.isfile(cfg):
       m=re.search(r'^model\s*=\s*\"([^\"]+)\"',open(cfg).read(),re.M); chair=m.group(1) if m else None
   if f:
       bound=re.search(r'^model\s*=\s*\"([^\"]+)\"',open(f).read(),re.M).group(1)
       seat='planner' if chair==bound else 'executor' if chair else 'unknown (no model in config.toml; Codex uses its bundled default)'
       print(f'codex: default model={chair!r} gk-planner={bound!r} -> {seat} seat')
   else: print('codex: gk-planner not installed')
   "
   ```
   This reports the *default* model. A session started with a different model
   is in a different seat, which is why the skill re-derives it every time
   rather than reading this output.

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
       || cp "$GK_HOME/agents/gk-planner.md" "$W/.claude/agents/"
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

8. **Have the skills ever been measured?** Firing counts say a skill ran; they
   do not say it changed anything. The eval suite (`evals/` in the plugin, or
   `claude-config/evals/` in a checkout) runs each case with the plugin and
   without it. Report when it was last run and what it showed:
   ```bash
   # `find`, not globs: an unmatched glob aborts the whole command under zsh,
   # which would report "never measured" over results that exist.
   find "${GK_HOME:-/nonexistent}/evals/results" ./claude-config/evals/results ./evals/results \
     -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | tail -1
   ```
   (Result directories are named by timestamp, so the last one sorted is the
   newest.) No results directory is a finding, not a failure: say "never measured" and
   give the command (`claude plugin eval <plugin path> --no-publish --runs 1`
   for a smoke run). Do not start an eval run from the doctor without being
   asked — it spends real tokens.

## Report format

One line per probe: `PASS`/`FAIL` + the command run + one-line evidence. End with the repair action for each FAIL (`claude plugin update groundskeeper@groundskeeper` for a plugin; `./install.sh --update` or `./install-codex.sh --update` from the repo for a copy-install; the companion-plugin commands in `prereqs.md`). Don't repair silently — the gap is information about how drift happened.
