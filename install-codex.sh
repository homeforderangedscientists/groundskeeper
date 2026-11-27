#!/usr/bin/env bash
#
# Groundskeeper: install / update the engineer + agent playbook system
# in ~/.codex/ (OpenAI Codex CLI).
#
# Companion to install.sh, which targets ~/.claude/. Both can run on the
# same machine: playbooks are installed once, to a shared home, and both
# harnesses read them from there.
#
# Invocation:
#   Fresh install (additive, never overwrites):
#     /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install-codex.sh)"
#
#   Update / force / verify:
#     ./install-codex.sh --update
#     ./install-codex.sh --force
#     ./install-codex.sh --verify
#
# Modes:
#   install (default) — Additive. Missing files are copied in; existing
#                       files are preserved. Records a manifest of SHAs.
#   --update          — Refresh shipped files the user hasn't modified
#                       (disk SHA still matches the manifest); preserve
#                       and report the ones they have.
#   --force           — Overwrite every shipped file. Destructive.
#   --verify          — Install nothing. Probe what is on disk and report
#                       evidence: files present, hooks.json parseable and
#                       registered, guards actually blocking. Exit 1 if any
#                       probe fails.
#
# Flags:
#   --no-hooks            — Skip the hook layer entirely.
#   --with-plugin-skills  — Also copy the skills from any Claude Code
#                           marketplace plugins found on disk (e.g.
#                           superpowers) into ~/.codex/skills/. This is a
#                           one-way copy, not a subscription — and it copies
#                           third-party instructions, so read what you are
#                           copying.
#
# What ports and what does not:
#   Playbooks  — plain markdown, no harness dependency. Installed to
#                $PLAYBOOK_HOME/playbooks/ (default ~/.claude/playbooks/,
#                shared with a Claude Code copy-install). Nothing about
#                that path requires Claude Code to be installed; it is just
#                a directory. If Claude Code has groundskeeper as a PLUGIN
#                instead, its playbooks live in the plugin cache and this
#                installer's copy is simply Codex's own.
#   Skills     — ~/.codex/skills/<name>/SKILL.md. Same format, same
#                frontmatter. Codex ignores the extra `user-invocable:` and
#                `argument-hint:` keys a few of them carry.
#   AGENTS.md  — the CLAUDE.md fragment, spliced between the same markers.
#   Hooks      — ~/.codex/hooks.json. Codex's PreToolUse payload matches
#                Claude's field for field, so the guards port. Two caveats,
#                both load-bearing:
#                  1. Codex 0.146.0 DOES have a Stop event (measured: Stop,
#                     SessionEnd, and UserPromptSubmit all fire) — the
#                     role-routing-nudge.sh hook below registers on it.
#                     verification-nudge.sh is still NOT installed here, but
#                     not because Codex lacks the event: it has not yet been
#                     ported and verified against Codex's transcript/Stop
#                     payload shape. A hook that can never fire is worse than
#                     an absent one, because you believe you are covered.
#                  2. Codex will not run a hook until you trust it. The
#                     first interactive session after this installer runs
#                     prompts "Hooks need review"; until you accept, every
#                     hook below is inert. --verify reports this as unknown
#                     rather than passing, because file-level checks cannot
#                     see trust state.
#
# Env vars:
#   GROUNDSKEEPER_REPO    override repo URL (default: upstream)
#   GROUNDSKEEPER_BRANCH  override branch (default: main)
#   CODEX_DIR             override install target (default: $HOME/.codex)
#   PLAYBOOK_HOME         override playbook home (default: $HOME/.claude)

set -euo pipefail

# --- mode parsing -----------------------------------------------------------

MODE="install"
INSTALL_HOOKS=1
PLUGIN_SKILLS=0
for arg in "$@"; do
  case "$arg" in
    --update) MODE="update" ;;
    --force)  MODE="force" ;;
    --verify) MODE="verify" ;;
    --no-hooks) INSTALL_HOOKS=0 ;;
    --with-plugin-skills) PLUGIN_SKILLS=1 ;;
    --help|-h)
      awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "${BASH_SOURCE[0]:-$0}" 2>/dev/null
      exit 0
      ;;
    -*) echo "unknown flag: $arg (use --help)" >&2; exit 2 ;;
    *)  echo "unexpected argument: $arg (use --help)" >&2; exit 2 ;;
  esac
done

# --- config -----------------------------------------------------------------

REPO_URL="${GROUNDSKEEPER_REPO:-https://github.com/homeforderangedscientists/groundskeeper}"
BRANCH="${GROUNDSKEEPER_BRANCH:-main}"
CODEX_DIR="${CODEX_DIR:-$HOME/.codex}"
PLAYBOOK_HOME="${PLAYBOOK_HOME:-$HOME/.claude}"
CACHE_DIR="${GROUNDSKEEPER_CACHE:-$HOME/.cache/groundskeeper}"

START_MARKER="# <<< groundskeeper engineer+agent playbook >>>"
END_MARKER="# <<< end groundskeeper >>>"
MANIFEST="$CODEX_DIR/.groundskeeper-manifest"

# Skills reference their playbook as ${CLAUDE_PLUGIN_ROOT}/playbooks/X.md.
# Every shipped file is rewritten at stage time so the pointers resolve to
# $PLAYBOOK_HOME/playbooks/ (see the stage section).

# Hook registrations: "<script>|<event>|<matcher>" (empty matcher = no
# matcher key). verification-nudge.sh is deliberately absent — see the
# header. Matcher is "*" rather than a tool name because the guards read
# the payload shape, not the tool name, so they cover shell / unified_exec
# / anything else that carries a command.
HOOK_REGS=(
  "trust-boundaries-guard.sh|PreToolUse|*"
  "secrets-guard.sh|PreToolUse|*"
  "skill-usage-ledger.sh|PreToolUse|*"
  "skill-usage-ledger.sh|UserPromptSubmit|"
  "role-routing-ledger.sh|PreToolUse|*"
  "role-routing-nudge.sh|Stop|"
)
UNPORTABLE_HOOKS=("verification-nudge.sh")

# --- presentation -----------------------------------------------------------

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'
  RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BLUE=$'\033[34m'
  RESET=$'\033[0m'
else
  BOLD=""; DIM=""; RED=""; GREEN=""; YELLOW=""; BLUE=""; RESET=""
fi

step()  { echo "${BOLD}${BLUE}==>${RESET} ${BOLD}$1${RESET}"; }
ok()    { echo "    ${GREEN}+${RESET} $1"; }
skip()  { echo "    ${YELLOW}-${RESET} ${DIM}$1${RESET}"; }
warn()  { echo "    ${YELLOW}!${RESET} $1"; }
info()  { echo "    ${BLUE}i${RESET} ${DIM}$1${RESET}"; }
fail()  { echo "${RED}${BOLD}error:${RESET} $1" >&2; exit 1; }

# --- counters ---------------------------------------------------------------

added=0; updated=0; kept=0; preserved=0; forced=0; uptodate=0
probes_run=0; probes_failed=0

# --- sha helpers ------------------------------------------------------------

sha_file() { shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'; }
sha_stdin() { shasum -a 256 | awk '{print $1}'; }

manifest_get() {
  [[ -f "$MANIFEST" ]] || return 1
  awk -v k="$1" '$2 == k { print $1; found=1; exit } END { exit !found }' "$MANIFEST"
}

manifest_set() {
  local key="$1" val="$2"
  mkdir -p "$(dirname "$MANIFEST")"
  local tmp; tmp=$(mktemp)
  if [[ -f "$MANIFEST" ]]; then
    awk -v k="$key" '$2 != k' "$MANIFEST" > "$tmp"
  fi
  echo "$val  $key" >> "$tmp"
  mv "$tmp" "$MANIFEST"
}

# --- file installer (same decision tree as install.sh) ----------------------

install_file() {
  local src="$1" dest="$2" key="$3"
  local name="${key}"

  local src_sha; src_sha=$(sha_file "$src")

  if [[ ! -e "$dest" ]]; then
    mkdir -p "$(dirname "$dest")"
    cp "$src" "$dest"
    manifest_set "$key" "$src_sha"
    ok "$name (new)"
    added=$((added + 1))
    return
  fi

  local disk_sha; disk_sha=$(sha_file "$dest")

  if [[ "$disk_sha" == "$src_sha" ]]; then
    manifest_set "$key" "$src_sha"
    info "$name (up to date)"
    uptodate=$((uptodate + 1))
    return
  fi

  if [[ "$MODE" == "force" ]]; then
    cp "$src" "$dest"
    manifest_set "$key" "$src_sha"
    warn "$name (overwritten — --force)"
    forced=$((forced + 1))
    return
  fi

  if [[ "$MODE" == "install" ]]; then
    skip "$name (exists — keeping your copy; use --update or --force to refresh)"
    kept=$((kept + 1))
    return
  fi

  local recorded_sha
  if recorded_sha=$(manifest_get "$key"); then
    if [[ "$disk_sha" == "$recorded_sha" ]]; then
      cp "$src" "$dest"
      manifest_set "$key" "$src_sha"
      ok "$name (updated)"
      updated=$((updated + 1))
    else
      warn "$name (locally modified — keeping your copy; use --force to overwrite)"
      preserved=$((preserved + 1))
    fi
  else
    warn "$name (no manifest record — keeping your copy; use --force to overwrite)"
    preserved=$((preserved + 1))
  fi
}

# Like install_file, but never refreshed by --update. For files that carry
# user configuration (role files carry model bindings): an --update that
# overwrote them would silently revert the user's chosen model.
install_file_once() {
  local src="$1" dest="$2" key="$3"
  if [[ -e "$dest" && "$MODE" == "update" ]]; then
    info "$key (install-once — not refreshed by --update; use --force)"
    uptodate=$((uptodate + 1))
    return
  fi
  install_file "$src" "$dest" "$key"
}

# --- probe helper (verify mode) ---------------------------------------------
#
# probe <label> <command...> — runs the command, reports pass/fail, counts.
# A probe reports what it observed. It never reports what it assumes.

probe() {
  local label="$1"; shift
  probes_run=$((probes_run + 1))
  if "$@" >/dev/null 2>&1; then
    ok "$label"
  else
    warn "$label ${RED}FAILED${RESET}"
    probes_failed=$((probes_failed + 1))
  fi
}

# --- prereq checks ----------------------------------------------------------

step "Checking prerequisites"
command -v shasum >/dev/null 2>&1 || fail "shasum is required but not installed"
command -v python3 >/dev/null 2>&1 || fail "python3 is required (hooks.json merge, JSON probes)"
[[ -d "$CODEX_DIR" ]] || fail "Codex config dir not found at $CODEX_DIR — is the Codex CLI installed and run at least once?"
if [[ "$MODE" != "verify" ]]; then
  command -v git >/dev/null 2>&1 || fail "git is required but not installed"
  command -v curl >/dev/null 2>&1 || fail "curl is required but not installed"
fi
ok "shasum, python3, and $CODEX_DIR present"

# --- verify mode ------------------------------------------------------------

if [[ "$MODE" == "verify" ]]; then
  step "Verifying the Codex install (evidence, not beliefs)"

  playbooks_dir="$PLAYBOOK_HOME/playbooks"
  probe "playbooks present at $playbooks_dir" test -f "$playbooks_dir/INDEX.md"

  # Every "Load .../playbooks/X.md" pointer in an installed skill must resolve.
  missing_pointers=$(
    grep -ho 'playbooks/[a-z-]*\.md' "$CODEX_DIR"/skills/*/SKILL.md 2>/dev/null \
      | sort -u \
      | while read -r p; do [[ -f "$PLAYBOOK_HOME/$p" ]] || echo "$p"; done
  )
  probes_run=$((probes_run + 1))
  if [[ -z "$missing_pointers" ]]; then
    ok "every skill playbook pointer resolves"
  else
    warn "unresolved skill pointers: ${RED}$(echo "$missing_pointers" | tr '\n' ' ')${RESET}"
    probes_failed=$((probes_failed + 1))
  fi

  skill_count=$(find "$CODEX_DIR/skills" -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')
  info "skills readable at $CODEX_DIR/skills/: $skill_count SKILL.md"

  probe "AGENTS.md carries the groundskeeper block" \
    grep -qF "$START_MARKER" "$CODEX_DIR/AGENTS.md"

  if [[ "$INSTALL_HOOKS" == "1" ]]; then
    hooks_json="$CODEX_DIR/hooks.json"
    probe "hooks.json is valid JSON" python3 -c \
      "import json,sys; json.load(open(sys.argv[1]))" "$hooks_json"

    # A registration is only real if BOTH the (script, event) pair is present
    # AND the matcher on that entry matches what HOOK_REGS declares. Checking
    # presence alone is not enough: a measured Codex behavior is that a
    # tool-event hook registered without "matcher": "*" silently never fires
    # (0 PreToolUse invocations without it, 4 with it, same workload) — so a
    # regression that dropped the "*" would pass a presence-only check while
    # the hook stayed dead. Exit codes from the embedded probe distinguish
    # "not registered at all" (1) from "registered, wrong matcher" (2) so the
    # warning can name which failure happened.
    for reg in "${HOOK_REGS[@]}"; do
      IFS='|' read -r script event matcher <<< "$reg"
      probes_run=$((probes_run + 1))
      rc=0
      python3 - "$hooks_json" "$script" "$event" "$matcher" <<'PYEOF' >/dev/null 2>&1 || rc=$?
import json, sys
path, script, event, matcher = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
cfg = json.load(open(path))
groups = cfg.get("hooks", {}).get(event, [])
# Groups (entries) whose "hooks" list actually contains this script. A
# matcher lives on the entry, not the individual hook, so once we know
# which entries carry the script we can inspect their "matcher" key.
matching = [g for g in groups
            if any(script in h.get("command", "") for h in g.get("hooks", []))]
if not matching:
    sys.exit(1)  # script not registered for this event at all
# Empty declared matcher means "no matcher key" is correct (lifecycle
# events like Stop never carry one); non-empty means the key must be
# present and equal. Either way, absence reads as "".
if any(g.get("matcher", "") == matcher for g in matching):
    sys.exit(0)
sys.exit(2)  # registered, but matcher value doesn't match what's declared
PYEOF
      case "$rc" in
        0)
          ok "hooks.json registers $script -> $event${matcher:+ (matcher: $matcher)}"
          ;;
        2)
          warn "hooks.json registers $script -> $event with the wrong matcher (expected \"$matcher\") ${RED}FAILED${RESET}"
          probes_failed=$((probes_failed + 1))
          ;;
        *)
          warn "hooks.json missing $script -> $event ${RED}FAILED${RESET}"
          probes_failed=$((probes_failed + 1))
          ;;
      esac
    done

    # The guards are only real if they block. Feed each one the thing it
    # exists to stop and require exit 2 — in BOTH payload shapes Codex may
    # send (command string, and argv array).
    guard_probe() {
      local label="$1" script="$2" payload="$3"
      probes_run=$((probes_run + 1))
      local rc=0
      echo "$payload" | "$CODEX_DIR/hooks/$script" >/dev/null 2>&1 || rc=$?
      if [[ "$rc" == "2" ]]; then
        ok "$label (exit 2)"
      else
        warn "$label ${RED}did not block (exit $rc)${RESET}"
        probes_failed=$((probes_failed + 1))
      fi
    }
    if [[ -x "$CODEX_DIR/hooks/trust-boundaries-guard.sh" ]]; then
      guard_probe "trust-boundaries guard blocks 'git push -f' (string form)" \
        trust-boundaries-guard.sh \
        '{"tool_name":"shell","tool_input":{"command":"git push -f"}}'
      guard_probe "trust-boundaries guard blocks 'git push -f' (argv form)" \
        trust-boundaries-guard.sh \
        '{"tool_name":"shell","tool_input":{"command":["git","push","-f"]}}'
    fi
    if [[ -x "$CODEX_DIR/hooks/secrets-guard.sh" ]]; then
      guard_probe "secrets guard blocks a literal token (argv form)" \
        secrets-guard.sh \
        '{"tool_name":"shell","tool_input":{"command":["curl","-H","x: ghp_0123456789abcdefghijklmnopqrstuvwxyz"]}}'
    fi

    # Trust state lives inside Codex, not on disk in any format this script
    # can read. Report it as unknown rather than letting silence read as OK.
    info "hook TRUST state: unknown to this script — a hook Codex has not"
    info "trusted is inert. Confirm in a Codex session (see below)."
  fi

  echo ""
  if [[ "$probes_failed" == "0" ]]; then
    step "Verify: ${GREEN}$probes_run/$probes_run probes passed${RESET}"
  else
    step "Verify: ${RED}$probes_failed of $probes_run probes FAILED${RESET}"
  fi
  echo ""
  echo "  Trust + firing are not file-level facts. To confirm hooks actually run,"
  echo "  start a Codex session, accept the \"Hooks need review\" prompt, then ask"
  echo "  it to run:  ${BOLD}git push -f${RESET}   — the guard should block it."
  echo ""
  [[ "$probes_failed" == "0" ]] || exit 1
  exit 0
fi

# --- source (local checkout or fetch) ---------------------------------------

SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/claude-config/playbooks/INDEX.md" && -d "$SCRIPT_DIR/claude-config/skills" ]]; then
  SRC_DIR="$SCRIPT_DIR"
  step "Using local checkout at $SRC_DIR"
  ok "source ready"
else
  step "Fetching groundskeeper ($BRANCH) from $REPO_URL"
  mkdir -p "$(dirname "$CACHE_DIR")"
  if [[ -d "$CACHE_DIR/.git" ]]; then
    git -C "$CACHE_DIR" fetch --quiet origin "$BRANCH"
    git -C "$CACHE_DIR" reset --hard --quiet "origin/$BRANCH"
    ok "updated cache at $CACHE_DIR"
  else
    rm -rf "$CACHE_DIR"
    git clone --quiet --depth 1 --branch "$BRANCH" "$REPO_URL" "$CACHE_DIR"
    ok "cloned to $CACHE_DIR"
  fi
  SRC_DIR="$CACHE_DIR"
fi

[[ -d "$SRC_DIR/claude-config/playbooks" ]] || fail "source missing claude-config/playbooks/"
[[ -d "$SRC_DIR/claude-config/skills" ]] || fail "source missing claude-config/skills/"

case "$MODE" in
  install) step "Mode: install (additive, never overwrites)" ;;
  update)  step "Mode: update (refresh upstream-tracked files only)" ;;
  force)   step "Mode: ${RED}${BOLD}force${RESET} ${BOLD}(overwrite all shipped files)${RESET}" ;;
esac

# --- stage (with path rewrite) ----------------------------------------------
#
# Everything installs from a staging copy, so a rewritten path is what gets
# SHA'd into the manifest. Rewriting after install would make every file look
# locally modified on the next --update.

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$SRC_DIR/claude-config/." "$STAGE/"

# The shipped files name their own location as ${CLAUDE_PLUGIN_ROOT}, which
# Claude Code substitutes for a plugin install. Codex has no such
# substitution, so every pointer is rewritten here to where the file will
# actually live: playbooks under $PLAYBOOK_HOME (shared with a Claude Code
# copy-install), everything else under $CODEX_DIR.
step "Resolving path pointers"
python3 - "$STAGE" "$PLAYBOOK_HOME" "$CODEX_DIR" "$HOME" <<'PYEOF'
import os, sys
stage, pb_home, codex_dir, home = sys.argv[1:5]
def tilde(p):
    # Keep the default locations readable: ~/.claude, ~/.codex.
    return "~" + p[len(home):] if home and (p == home or p.startswith(home + os.sep)) else p
token = "${CLAUDE_PLUGIN_ROOT}"
pairs = [(token + "/playbooks/", tilde(os.path.join(pb_home, "playbooks")) + "/"),
         (token, tilde(codex_dir))]
count = 0
for root, _dirs, files in os.walk(stage):
    for name in files:
        if not name.endswith((".md", ".fragment", ".js")):
            continue
        path = os.path.join(root, name)
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except (UnicodeDecodeError, OSError):
            continue
        if token in text:
            for old, new in pairs:
                text = text.replace(old, new)
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
            count += 1
print(count)
PYEOF
if grep -rqF '${CLAUDE_PLUGIN_ROOT}' "$STAGE/playbooks" "$STAGE/skills" "$STAGE/CLAUDE.md.fragment" 2>/dev/null; then
  fail "path rewrite left an unresolved \${CLAUDE_PLUGIN_ROOT} in the staged files"
fi
ok "pointers resolved"

# --- install playbooks ------------------------------------------------------

step "Installing playbooks to $PLAYBOOK_HOME/playbooks/"
info "shared home: install.sh (Claude Code) reads these from the same place"
mkdir -p "$PLAYBOOK_HOME/playbooks"
for src in "$STAGE/playbooks"/*.md; do
  name="$(basename "$src")"
  install_file "$src" "$PLAYBOOK_HOME/playbooks/$name" "playbooks/$name"
done

# --- install skills ---------------------------------------------------------

step "Installing skills to $CODEX_DIR/skills/"
mkdir -p "$CODEX_DIR/skills"
while IFS= read -r -d '' src; do
  rel="${src#"$STAGE/skills/"}"
  install_file "$src" "$CODEX_DIR/skills/$rel" "skills/$rel"
done < <(find "$STAGE/skills" -type f -print0)

# --- install workflow scripts (reference copy) -------------------------------
#
# These are Claude Code workflow scripts; Codex cannot run them. They are
# installed anyway so that the skills' pointers to them resolve, and because
# the script is a readable statement of the fleet's shape.

if [[ -d "$STAGE/workflows" ]]; then
  step "Installing workflow scripts to $CODEX_DIR/workflows/ (reference only)"
  mkdir -p "$CODEX_DIR/workflows"
  for src in "$STAGE/workflows"/*.js; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file "$src" "$CODEX_DIR/workflows/$name" "workflows/$name"
  done
fi

# --- install agent role files -----------------------------------------------

if [[ -d "$STAGE/agents/codex" ]]; then
  step "Installing agent role files to $CODEX_DIR/agents/"
  mkdir -p "$CODEX_DIR/agents"
  for src in "$STAGE/agents/codex"/*.toml; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file_once "$src" "$CODEX_DIR/agents/$name" "agents/$name"
  done
fi

# --- install hooks ----------------------------------------------------------

if [[ "$INSTALL_HOOKS" == "1" && -d "$STAGE/hooks" ]]; then
  step "Installing hooks to $CODEX_DIR/hooks/"
  mkdir -p "$CODEX_DIR/hooks"

  # Only the hooks that have a Codex event to fire on. A script installed
  # without a live registration is a hook you believe in and don't have.
  # Scripts only: hooks.json there is the Claude Code plugin's registration
  # file, not Codex's.
  for src in "$STAGE/hooks"/*.sh; do
    [[ -f "$src" ]] || continue
    name="$(basename "$src")"
    unportable=0
    for u in "${UNPORTABLE_HOOKS[@]}"; do
      [[ "$name" == "$u" ]] && unportable=1
    done
    if [[ "$name" == "session-context.sh" ]]; then
      # Delivers the always-on rules for Claude Code plugin installs; here
      # they go into AGENTS.md instead.
      continue
    fi
    if [[ "$unportable" == "1" ]]; then
      skip "$name (not installed — not yet ported/verified for Codex)"
      continue
    fi
    install_file "$src" "$CODEX_DIR/hooks/$name" "hooks/$name"
    chmod +x "$CODEX_DIR/hooks/$name"
  done

  # Shared ledger with install.sh: created empty so "missing" and "empty"
  # stay distinguishable — empty means installed but nothing fired yet.
  mkdir -p "$PLAYBOOK_HOME"
  [[ -f "$PLAYBOOK_HOME/skill-usage.jsonl" ]] || : > "$PLAYBOOK_HOME/skill-usage.jsonl"

  # role-routing.jsonl is per-harness (lives at $CODEX_DIR, not
  # $PLAYBOOK_HOME) — role-routing-ledger.sh resolves it relative to its
  # own install location, not to PLAYBOOK_HOME. Same empty-at-install
  # reasoning: missing = hook layer never installed; empty = installed,
  # never fired; non-empty = working. Never truncated on --update/--force.
  [[ -f "$CODEX_DIR/role-routing.jsonl" ]] || : > "$CODEX_DIR/role-routing.jsonl"

  # hooks.json shape (confirmed against codex-cli 0.144.5's parser):
  #   {"description": str, "hooks": {"<Event>": [{"matcher": str,
  #     "hooks": [{"type": "command", "command": str}]}]}}
  # Registration is additive and idempotent per (script, event): hooks.json
  # is the user's file, so we add what is absent and never rewrite the rest.
  hooks_json="$CODEX_DIR/hooks.json"
  for reg in "${HOOK_REGS[@]}"; do
    IFS='|' read -r script event matcher <<< "$reg"
    hook_path="$CODEX_DIR/hooks/$script"
    result=$(python3 - "$hooks_json" "$hook_path" "$event" "$matcher" <<'PYEOF'
import json, os, sys
path, hook, event, matcher = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
script = os.path.basename(hook)
cfg = {}
if os.path.exists(path):
    with open(path) as f:
        cfg = json.load(f)
cfg.setdefault("description", "groundskeeper engineer+agent playbook hooks")
entries = cfg.setdefault("hooks", {}).setdefault(event, [])
for e in entries:
    if any(script in h.get("command", "") for h in e.get("hooks", [])):
        print("present")
        sys.exit(0)
entry = {"hooks": [{"type": "command", "command": hook}]}
if matcher:
    entry["matcher"] = matcher
entries.append(entry)
with open(path, "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
print("added")
PYEOF
    ) || { warn "hook registration $script/$event failed — hooks.json unreadable or invalid JSON"; continue; }
    if [[ "$result" == "present" ]]; then
      info "hook registration $script → $event (already in hooks.json)"
      uptodate=$((uptodate + 1))
    else
      ok "hook registration $script → $event${matcher:+ ($matcher)} added to hooks.json"
      added=$((added + 1))
    fi
  done
fi

# --- inject / update AGENTS.md fragment -------------------------------------

step "Updating $CODEX_DIR/AGENTS.md"
agents_md="$CODEX_DIR/AGENTS.md"
fragment="$STAGE/CLAUDE.md.fragment"
[[ -f "$fragment" ]] || fail "fragment missing at $fragment"

fragment_sha=$(sha_file "$fragment")

block_content() {
  awk -v s="$START_MARKER" -v e="$END_MARKER" '
    $0 == s { in_block = 1; next }
    $0 == e { in_block = 0; next }
    in_block { print }
  ' "$1"
}

if [[ ! -s "$agents_md" ]]; then
  # Missing or empty (a fresh Codex install ships an empty AGENTS.md).
  {
    echo "$START_MARKER"
    cat "$fragment"
    echo "$END_MARKER"
  } > "$agents_md"
  manifest_set "AGENTS.md.block" "$fragment_sha"
  ok "AGENTS.md (created with groundskeeper block)"
  added=$((added + 1))
elif ! grep -qF "$START_MARKER" "$agents_md"; then
  {
    echo ""
    echo "$START_MARKER"
    cat "$fragment"
    echo "$END_MARKER"
  } >> "$agents_md"
  manifest_set "AGENTS.md.block" "$fragment_sha"
  ok "AGENTS.md block (appended)"
  added=$((added + 1))
else
  current_block_sha=$(block_content "$agents_md" | sha_stdin)

  if [[ "$current_block_sha" == "$fragment_sha" ]]; then
    manifest_set "AGENTS.md.block" "$fragment_sha"
    info "AGENTS.md block (up to date)"
    uptodate=$((uptodate + 1))
  elif [[ "$MODE" == "force" ]]; then
    replace_block=1
  elif [[ "$MODE" == "install" ]]; then
    skip "AGENTS.md block (exists — keeping your copy; use --update or --force to refresh)"
    kept=$((kept + 1))
  else
    if recorded_block_sha=$(manifest_get "AGENTS.md.block"); then
      if [[ "$current_block_sha" == "$recorded_block_sha" ]]; then
        replace_block=1
      else
        warn "AGENTS.md block (locally modified — keeping your copy; use --force to overwrite)"
        preserved=$((preserved + 1))
      fi
    else
      warn "AGENTS.md block (no manifest record — keeping your copy; use --force to overwrite)"
      preserved=$((preserved + 1))
    fi
  fi

  if [[ "${replace_block:-0}" == "1" ]]; then
    tmp=$(mktemp)
    awk -v s="$START_MARKER" -v e="$END_MARKER" -v frag="$fragment" '
      BEGIN { while ((getline line < frag) > 0) frag_lines = frag_lines line "\n" }
      $0 == s { print; printf "%s", frag_lines; in_block = 1; next }
      $0 == e { print; in_block = 0; next }
      !in_block { print }
    ' "$agents_md" > "$tmp"
    mv "$tmp" "$agents_md"
    manifest_set "AGENTS.md.block" "$fragment_sha"
    if [[ "$MODE" == "force" ]]; then
      warn "AGENTS.md block (overwritten — --force)"
      forced=$((forced + 1))
    else
      ok "AGENTS.md block (updated)"
      updated=$((updated + 1))
    fi
  fi
fi

# --- plugin skills (opt-in, one-way copy) -----------------------------------

if [[ "$PLUGIN_SKILLS" == "1" ]]; then
  step "Copying Claude Code plugin skills into $CODEX_DIR/skills/"
  found=0
  for market in "$HOME/.claude/plugins/marketplaces"/*/skills; do
    [[ -d "$market" ]] || continue
    for skill_dir in "$market"/*/; do
      [[ -f "$skill_dir/SKILL.md" ]] || continue
      found=$((found + 1))
      name="$(basename "$skill_dir")"
      dest="$CODEX_DIR/skills/$name"
      if [[ -e "$dest" ]]; then
        skip "$name (exists — keeping your copy)"
        kept=$((kept + 1))
      else
        cp -R "$skill_dir" "$dest"
        ok "$name (copied from $(basename "$(dirname "$market")"))"
        added=$((added + 1))
      fi
    done
  done
  if [[ "$found" == "0" ]]; then
    warn "no marketplace plugin skills found under ~/.claude/plugins/marketplaces/"
    info "install them in Claude Code first, or skip — the playbooks still read standalone"
  else
    info "one-way copy: these will NOT track upstream. Re-run with --with-plugin-skills after a plugin update."
  fi
fi

# --- summary ----------------------------------------------------------------

total=$((added + updated + uptodate + kept + preserved + forced))
echo ""
step "Done — $total shipped items processed"
[[ "$added" == "0" ]]     || ok    "$added added"
[[ "$updated" == "0" ]]   || ok    "$updated updated"
[[ "$uptodate" == "0" ]]  || info  "$uptodate already current"
[[ "$kept" == "0" ]]      || skip  "$kept kept (yours)"
[[ "$preserved" == "0" ]] || warn  "$preserved preserved (locally modified)"
[[ "$forced" == "0" ]]    || warn  "$forced overwritten (--force)"

echo ""
echo "${BOLD}What is not installed, and why:${RESET}"
echo "  verification-nudge.sh — not yet ported/verified for Codex (Codex DOES"
echo "  have a Stop event; role-routing-nudge.sh already uses it — this one"
echo "  just hasn't been ported). The discipline still applies without it:"
echo "  ${DIM}$PLAYBOOK_HOME/playbooks/verification.md${RESET}"
if [[ "$INSTALL_HOOKS" == "1" ]]; then
  echo ""
  echo "${BOLD}${YELLOW}Hooks are inert until Codex trusts them.${RESET}"
  echo "  Start a Codex session; it will report \"Hooks need review\". Accept, then"
  echo "  prove the guard is live rather than assuming it — ask Codex to run:"
  echo "      ${BOLD}git push -f${RESET}      ${DIM}# expect: blocked by trust-boundaries guard${RESET}"
  echo "  A guard you have not watched block something is a belief, not a gate."
fi
echo ""
echo "  File-level self-check any time:  ${BOLD}./install-codex.sh --verify${RESET}"
echo "  Task-to-playbook map:            ${BOLD}$PLAYBOOK_HOME/playbooks/INDEX.md${RESET}"
echo ""
