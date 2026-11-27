#!/usr/bin/env bash
#
# Groundskeeper: install / update the engineer + agent playbook system
# in ~/.claude/ by copying files.
#
# For Claude Code, the plugin is the preferred way to install:
#     claude plugin marketplace add homeforderangedscientists/groundskeeper
#     claude plugin install groundskeeper@groundskeeper
# It gives namespacing, versioned updates, a real uninstall, and hook
# registration that never touches your settings.json. This script remains
# for machines where plugins are unavailable or unwanted. Do not run both:
# the same skills would load twice. To move from this script to the plugin,
# run `./install.sh --uninstall` first.
#
# Invocation:
#   Fresh install (additive, never overwrites):
#     /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)"
#
#   Update (refresh upstream-tracked files the user hasn't modified):
#     /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)" _ --update
#
#   Force overwrite (clobber all local changes — destructive):
#     /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/homeforderangedscientists/groundskeeper/main/install.sh)" _ --force
#
#   From a local checkout:
#     ./install.sh [--update|--force]
#
# Modes:
#   install (default) — Additive. Missing files are copied in; existing
#                       files are preserved. Records a manifest of SHAs
#                       for update-mode tracking.
#   --update          — For each shipped file, compare disk SHA to the
#                       SHA recorded at last install. If they match (user
#                       hasn't touched it), refresh to the new version.
#                       If they differ (user-modified), preserve and
#                       report. New shipped files are installed fresh.
#   --force           — Overwrite every shipped file regardless of local
#                       modifications. Destructive. Use with deliberation.
#   --uninstall       — Remove what this script installed: every manifest-
#                       tracked file you have not modified, the hook
#                       registrations in settings.json (after backing it
#                       up), and the CLAUDE.md block. Files you edited are
#                       kept and listed; add --force to remove those too.
#                       Ledgers (*.jsonl) are your data and are never
#                       removed. Plugins are not touched.
#
# Flags:
#   --no-plugins      — Skip the companion plugin entirely.
#   --update-plugins  — Also update the companion plugin to its latest
#                       upstream version. Off by default: see below.
#
# Companion plugin:
#   Four playbooks point at skills from the `superpowers` plugin for running
#   a loop step at full weight. The installer installs it if absent. It does
#   NOT update it unless asked: that plugin injects instructions into every
#   session, so a new upstream version is new third-party instructions with
#   that authority, and it should arrive because you chose it, not because
#   you refreshed some playbooks. PLUGIN_DEPS below records the version
#   these playbooks were last checked against; the installer reports when
#   yours differs.
#
# Hooks:
#   Hook scripts install to ~/.claude/hooks/ (manifest-tracked). Their
#   registration in settings.json is additive and idempotent: added once
#   if absent, never rewritten — settings.json is the user's file.
#
# Env vars:
#   GROUNDSKEEPER_REPO    override repo URL (default: upstream)
#   GROUNDSKEEPER_BRANCH  override branch (default: main)
#   CLAUDE_DIR            override install target (default: $HOME/.claude)

set -euo pipefail

# --- mode parsing -----------------------------------------------------------

MODE="install"
INSTALL_PLUGINS=1
UPDATE_PLUGINS=0
FORCE=0
UNINSTALL=0
for arg in "$@"; do
  case "$arg" in
    --update) MODE="update" ;;
    --force)  MODE="force"; FORCE=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --no-plugins) INSTALL_PLUGINS=0 ;;
    --update-plugins) UPDATE_PLUGINS=1 ;;
    --help|-h)
      awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "${BASH_SOURCE[0]:-$0}" 2>/dev/null
      exit 0
      ;;
    -*) echo "unknown flag: $arg (use --help)" >&2; exit 2 ;;
    *)  echo "unexpected argument: $arg (use --help)" >&2; exit 2 ;;
  esac
done
[[ "$UNINSTALL" == "1" ]] && MODE="uninstall"

# --- config -----------------------------------------------------------------

REPO_URL="${GROUNDSKEEPER_REPO:-https://github.com/homeforderangedscientists/groundskeeper}"
BRANCH="${GROUNDSKEEPER_BRANCH:-main}"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
CACHE_DIR="${GROUNDSKEEPER_CACHE:-$HOME/.cache/groundskeeper}"

START_MARKER="# <<< groundskeeper engineer+agent playbook >>>"
END_MARKER="# <<< end groundskeeper >>>"
MANIFEST="$CLAUDE_DIR/.groundskeeper-manifest"

# Companion plugin (see playbooks/prereqs.md).
# Format: "<plugin>|<marketplace-name>|<marketplace-source>|<tested-version>"
#
#   superpowers — four playbooks point at its skills for full-weight steps.
#
# The fourth field is the version these playbooks were last checked against.
# It is a record, not an enforced pin: the installer warns when the installed
# version differs so that a silent upstream change becomes a visible one.
#
# example-skills used to be installed here by default. It is a bundle of
# about a dozen mostly unrelated skills, each costing description tokens in
# every session, and the two that served a playbook rule are now covered by
# harness built-ins. Install it yourself if you want it.
PLUGIN_DEPS=(
  "superpowers|superpowers-marketplace|obra/superpowers-marketplace|7.0.2"
)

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

# --- file installer (the decision tree) -------------------------------------
#
# install_file <src_path> <dest_path> <manifest_key>
#
# Decides what to do based on MODE + manifest + disk state. Updates counters.

install_file() {
  local src="$1" dest="$2" key="$3"
  local name="${key}"

  local src_sha; src_sha=$(sha_file "$src")

  # Case 1: destination missing → fresh install
  if [[ ! -e "$dest" ]]; then
    mkdir -p "$(dirname "$dest")"
    cp "$src" "$dest"
    manifest_set "$key" "$src_sha"
    ok "$name (new)"
    added=$((added + 1))
    return
  fi

  local disk_sha; disk_sha=$(sha_file "$dest")

  # Case 2: on-disk already matches shipped → nothing to do, just sync manifest
  if [[ "$disk_sha" == "$src_sha" ]]; then
    manifest_set "$key" "$src_sha"
    info "$name (up to date)"
    uptodate=$((uptodate + 1))
    return
  fi

  # Case 3: --force mode → overwrite unconditionally
  if [[ "$MODE" == "force" ]]; then
    cp "$src" "$dest"
    manifest_set "$key" "$src_sha"
    warn "$name (overwritten — --force)"
    forced=$((forced + 1))
    return
  fi

  # Case 4: install mode → preserve user copy (additive behavior)
  if [[ "$MODE" == "install" ]]; then
    skip "$name (exists — keeping your copy; use --update or --force to refresh)"
    kept=$((kept + 1))
    return
  fi

  # Case 5: --update mode
  local recorded_sha
  if recorded_sha=$(manifest_get "$key"); then
    if [[ "$disk_sha" == "$recorded_sha" ]]; then
      # User hasn't touched since install → safe to update
      cp "$src" "$dest"
      manifest_set "$key" "$src_sha"
      ok "$name (updated)"
      updated=$((updated + 1))
    else
      # User has modified → preserve, report
      warn "$name (locally modified — keeping your copy; use --force to overwrite)"
      preserved=$((preserved + 1))
    fi
  else
    # No manifest record → can't distinguish user edit from pre-manifest state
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

# --- prereq checks ----------------------------------------------------------

step "Checking prerequisites"
command -v shasum >/dev/null 2>&1 || fail "shasum is required but not installed"
[[ -d "$CLAUDE_DIR" ]] || fail "Claude Code config dir not found at $CLAUDE_DIR — is Claude Code installed?"
if [[ "$MODE" != "uninstall" ]]; then
  command -v git >/dev/null 2>&1 || fail "git is required but not installed"
  command -v curl >/dev/null 2>&1 || fail "curl is required but not installed"
fi
ok "prerequisites and $CLAUDE_DIR present"

# --- uninstall --------------------------------------------------------------
#
# Removes only what the manifest says this script put there, and only when the
# file on disk still matches what was installed. A file you edited is yours:
# it is kept and named, unless --force. Nothing here needs the source repo.

if [[ "$MODE" == "uninstall" ]]; then
  [[ -f "$MANIFEST" ]] || fail "no manifest at $MANIFEST — nothing this script can prove it installed. Remove files by hand (see README)."
  step "Uninstalling groundskeeper from $CLAUDE_DIR"
  removed=0; kept_modified=0; gone=0
  kept_list=()
  touched_dirs=()
  while read -r sha key; do
    [[ -n "$key" ]] || continue
    [[ "$key" == "CLAUDE.md.block" ]] && continue
    dest="$CLAUDE_DIR/$key"
    if [[ ! -e "$dest" ]]; then
      gone=$((gone + 1)); continue
    fi
    if [[ "$(sha_file "$dest")" == "$sha" || "$FORCE" == "1" ]]; then
      rm -f "$dest"
      removed=$((removed + 1))
      touched_dirs+=("$(dirname "$dest")")
    else
      kept_list+=("$key")
      kept_modified=$((kept_modified + 1))
    fi
  done < "$MANIFEST"
  # Remove a directory only if a file of ours was just removed from it and it
  # is now empty, walking upward but never as far as $CLAUDE_DIR itself. An
  # empty directory we never put anything in is the user's, and stays — and
  # so do the top-level skills/ and agents/ directories, which Claude Code
  # and the user own.
  for d in ${touched_dirs[@]+"${touched_dirs[@]}"}; do
    while [[ "$d" != "$CLAUDE_DIR" && "$d" == "$CLAUDE_DIR"/* ]]; do
      case "$d" in "$CLAUDE_DIR/skills"|"$CLAUDE_DIR/agents") break ;; esac
      rmdir "$d" 2>/dev/null || break
      d="$(dirname "$d")"
    done
  done
  ok "$removed file(s) removed; $gone already gone"
  if [[ "$kept_modified" -gt 0 ]]; then
    warn "$kept_modified locally modified file(s) kept (re-run with --uninstall --force to remove):"
    for k in "${kept_list[@]}"; do info "$k"; done
  fi

  # Hook registrations. settings.json is the user's file. Remove only entries
  # whose command is exactly one of the scripts this installer registers, at
  # this install's path — a hook of the user's own that happens to live in
  # the same hooks/ directory is not ours and is left alone.
  GK_HOOK_SCRIPTS="trust-boundaries-guard.sh secrets-guard.sh verification-nudge.sh skill-usage-ledger.sh role-routing-ledger.sh role-routing-nudge.sh"
  settings_json="$CLAUDE_DIR/settings.json"
  if [[ -f "$settings_json" ]] && command -v python3 >/dev/null 2>&1; then
    stamp="$(date +%Y%m%d-%H%M%S)"
    bak="$settings_json.groundskeeper-bak-$stamp"
    if out=$(python3 - "$settings_json" "$CLAUDE_DIR/hooks" "$bak" $GK_HOOK_SCRIPTS <<'PYEOF'
import json, os, shutil, sys
path, hooks_dir, bak = sys.argv[1], sys.argv[2], sys.argv[3]
ours = {os.path.join(hooks_dir, s) for s in sys.argv[4:]}
with open(path) as f:
    settings = json.load(f)          # invalid JSON raises: caller reports it
removed = 0
hooks = settings.get("hooks", {})
for event in list(hooks):
    groups = []
    for g in hooks[event]:
        inner = [h for h in g.get("hooks", []) if h.get("command", "").strip().strip('"') not in ours]
        removed += len(g.get("hooks", [])) - len(inner)
        if inner:
            g = dict(g); g["hooks"] = inner; groups.append(g)
        elif not g.get("hooks"):
            groups.append(g)             # an entry that was already empty is not ours to drop
    if groups:
        hooks[event] = groups
    else:
        del hooks[event]
if removed:
    # A fresh, timestamped copy of the file exactly as it is now, taken only
    # when something is about to change. Never reuses an older backup.
    shutil.copy2(path, bak)
    with open(path, "w") as f:
        json.dump(settings, f, indent=2)
        f.write("\n")
print(removed)
PYEOF
    ); then
      if [[ "$out" == "0" ]]; then
        info "no groundskeeper hook registrations found in settings.json"
      else
        ok "$out hook registration(s) removed from settings.json (backup: $(basename "$bak"))"
      fi
    else
      warn "settings.json could not be parsed — ${RED}hook registrations were NOT removed${RESET}"
      info "the hook scripts are gone, so remove these entries from $settings_json by hand:"
      for s in $GK_HOOK_SCRIPTS; do info "  $CLAUDE_DIR/hooks/$s"; done
    fi
  elif [[ -f "$settings_json" ]]; then
    warn "python3 not found — hook registrations left in settings.json; remove them by hand"
  fi

  # CLAUDE.md block: removed if unmodified since install, or with --force.
  claude_md="$CLAUDE_DIR/CLAUDE.md"
  block_kept=0
  if [[ -f "$claude_md" ]] && grep -qF "$START_MARKER" "$claude_md"; then
    cur=$(awk -v s="$START_MARKER" -v e="$END_MARKER" '$0==s{b=1;next} $0==e{b=0;next} b{print}' "$claude_md" | sha_stdin)
    rec=$(manifest_get "CLAUDE.md.block" || true)
    if ! grep -qxF "$END_MARKER" "$claude_md"; then
      # Without the end marker there is no way to know where the block stops;
      # removing "from the start marker on" would delete whatever the user
      # wrote after it. Refuse, even with --force.
      warn "CLAUDE.md has the start marker but no end marker — block left in place; remove it by hand"
      block_kept=1
    elif [[ "$cur" == "$rec" || "$FORCE" == "1" ]]; then
      tmp=$(mktemp)
      awk -v s="$START_MARKER" -v e="$END_MARKER" '$0==s{b=1;next} $0==e{b=0;next} !b{print}' "$claude_md" > "$tmp"
      cp "$claude_md" "$claude_md.groundskeeper-bak-$(date +%Y%m%d-%H%M%S)"
      # Write through the existing path rather than mv over it, so a
      # symlinked CLAUDE.md stays a symlink and keeps its permissions.
      cat "$tmp" > "$claude_md"; rm -f "$tmp"
      ok "CLAUDE.md block removed (a backup of the file as it was is beside it)"
    else
      warn "CLAUDE.md block was edited since install — kept (use --uninstall --force to remove)"
      block_kept=1
    fi
  fi

  if [[ "$kept_modified" == "0" && "$block_kept" == "0" ]]; then
    rm -f "$MANIFEST"
    ok "manifest removed"
  else
    info "manifest kept, because some installed items remain"
  fi
  echo
  echo "Left in place on purpose: $CLAUDE_DIR/skill-usage.jsonl and role-routing.jsonl (your data),"
  echo "and any marketplace plugins (remove with: claude plugin uninstall <name>)."
  echo "Restart Claude Code to pick up the change."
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

# Sanity-check the source layout
[[ -d "$SRC_DIR/claude-config/playbooks" ]] || fail "source missing claude-config/playbooks/"
[[ -d "$SRC_DIR/claude-config/skills" ]] || fail "source missing claude-config/skills/"
[[ -d "$SRC_DIR/claude-config/agents" ]] || fail "source missing claude-config/agents/"

# --- stage (with path rewrite) -----------------------------------------------
#
# The shipped files refer to their own location as ${CLAUDE_PLUGIN_ROOT}, which
# Claude Code substitutes when they load from a plugin. A copy-install has no
# such substitution, so the pointer is rewritten to the real install path
# here. Everything installs from this staging copy, so the rewritten text is
# what gets SHA'd into the manifest; rewriting after install would make every
# file look locally modified on the next --update.

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$SRC_DIR/claude-config/." "$STAGE/"
if [[ "$CLAUDE_DIR" == "$HOME/.claude" ]]; then
  POINTER="~/.claude"
else
  POINTER="$CLAUDE_DIR"
fi
while IFS= read -r -d '' f; do
  if grep -qF '${CLAUDE_PLUGIN_ROOT}' "$f" 2>/dev/null; then
    tmp="$f.gk-tmp"
    # '|' cannot appear in a sane install path; fail loudly if it does.
    [[ "$POINTER" != *"|"* ]] || fail "install path contains '|': $POINTER"
    sed 's|\${CLAUDE_PLUGIN_ROOT}|'"$POINTER"'|g' "$f" > "$tmp" && mv "$tmp" "$f"
  fi
done < <(find "$STAGE" -type f \( -name '*.md' -o -name '*.fragment' -o -name '*.js' \) -print0)
if grep -rqF '${CLAUDE_PLUGIN_ROOT}' "$STAGE/playbooks" "$STAGE/skills" "$STAGE/CLAUDE.md.fragment" 2>/dev/null; then
  fail "path rewrite left an unresolved \${CLAUDE_PLUGIN_ROOT} in the staged files"
fi

# --- announce mode ----------------------------------------------------------

case "$MODE" in
  install) step "Mode: install (additive, never overwrites)" ;;
  update)  step "Mode: update (refresh upstream-tracked files only)" ;;
  force)   step "Mode: ${RED}${BOLD}force${RESET} ${BOLD}(overwrite all shipped files)${RESET}" ;;
esac

# --- install playbooks ------------------------------------------------------

step "Installing playbooks to $CLAUDE_DIR/playbooks/"
mkdir -p "$CLAUDE_DIR/playbooks"
for src in "$STAGE/playbooks"/*.md; do
  name="$(basename "$src")"
  install_file "$src" "$CLAUDE_DIR/playbooks/$name" "playbooks/$name"
done

# --- install skills ---------------------------------------------------------

step "Installing skills to $CLAUDE_DIR/skills/"
mkdir -p "$CLAUDE_DIR/skills"
# Walk every file under each skill dir (SKILL.md + examples/*.md + anything else)
while IFS= read -r -d '' src; do
  rel="${src#"$STAGE/skills/"}"
  install_file "$src" "$CLAUDE_DIR/skills/$rel" "skills/$rel"
done < <(find "$STAGE/skills" -type f -print0)

# --- install workflow scripts -------------------------------------------------

if [[ -d "$STAGE/workflows" ]]; then
  step "Installing workflow scripts to $CLAUDE_DIR/workflows/"
  mkdir -p "$CLAUDE_DIR/workflows"
  for src in "$STAGE/workflows"/*.js; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file "$src" "$CLAUDE_DIR/workflows/$name" "workflows/$name"
  done
fi

# --- install agent role files -----------------------------------------------
#
# install_file_once: these carry the user's model bindings. Re-pointing a role
# at a new model is a one-line edit here, and --update must not undo it.

if [[ -d "$STAGE/agents" ]]; then
  step "Installing agent role files to $CLAUDE_DIR/agents/"
  mkdir -p "$CLAUDE_DIR/agents"
  for src in "$STAGE/agents"/*.md; do
    [[ -e "$src" ]] || continue
    name="$(basename "$src")"
    install_file_once "$src" "$CLAUDE_DIR/agents/$name" "agents/$name"
  done
fi

# --- install hooks ------------------------------------------------------------
#
# Hook scripts are files (manifest-tracked like everything else); the
# registration in settings.json is additive and idempotent — we never touch
# settings.json if the hook is already registered, and never in --force mode
# either (settings.json is the user's file, not a shipped file).

if [[ -d "$STAGE/hooks" ]]; then
  step "Installing hooks to $CLAUDE_DIR/hooks/"
  mkdir -p "$CLAUDE_DIR/hooks"
  # Scripts only. hooks.json is the plugin's registration file, and
  # session-context.sh delivers the always-on rules for plugin installs —
  # here those rules go into CLAUDE.md instead, and delivering them twice
  # would be noise.
  for src in "$STAGE/hooks"/*.sh; do
    [[ -f "$src" ]] || continue
    name="$(basename "$src")"
    [[ "$name" == "session-context.sh" ]] && continue
    install_file "$src" "$CLAUDE_DIR/hooks/$name" "hooks/$name"
    chmod +x "$CLAUDE_DIR/hooks/$name"
  done

  # The usage ledger is created empty at install so its absence is
  # diagnostic: empty = installed but nothing fired yet; missing = the
  # hook layer never installed. Never manifest-tracked — it's user data.
  [[ -f "$CLAUDE_DIR/skill-usage.jsonl" ]] || : > "$CLAUDE_DIR/skill-usage.jsonl"

  # Same reasoning for the role-routing ledger: created empty at install,
  # never truncated on --update/--force. Missing = hook layer never
  # installed; empty = installed, hook never fired; non-empty = working.
  [[ -f "$CLAUDE_DIR/role-routing.jsonl" ]] || : > "$CLAUDE_DIR/role-routing.jsonl"

  # Registrations: "<script>|<event>|<matcher>" (empty matcher = event-level
  # hook, e.g. Stop). Idempotency key is the script filename.
  # A script may register under MORE THAN ONE event (the usage ledger
  # listens on PreToolUse and UserPromptSubmit), so idempotency is checked
  # per (script, event) inside the python merge — not by grepping the file
  # for the script name, which would skip second registrations.
  HOOK_REGS=(
    "trust-boundaries-guard.sh|PreToolUse|Bash"
    "secrets-guard.sh|PreToolUse|Bash"
    "verification-nudge.sh|Stop|"
    "skill-usage-ledger.sh|PreToolUse|Skill"
    "skill-usage-ledger.sh|UserPromptSubmit|"
    "role-routing-ledger.sh|PreToolUse|*"
    "role-routing-nudge.sh|Stop|"
  )

  settings_json="$CLAUDE_DIR/settings.json"
  if ! command -v python3 >/dev/null 2>&1; then
    warn "python3 not found — cannot register hooks in settings.json"
    info "register manually per claude-config/hooks/* header comments"
  else
    for reg in "${HOOK_REGS[@]}"; do
      IFS='|' read -r script event matcher <<< "$reg"
      hook_path="$CLAUDE_DIR/hooks/$script"
      result=$(python3 - "$settings_json" "$hook_path" "$event" "$matcher" <<'PYEOF'
import json, os, sys
path, hook, event, matcher = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
script = os.path.basename(hook)
settings = {}
if os.path.exists(path):
    with open(path) as f:
        settings = json.load(f)
entries = settings.setdefault("hooks", {}).setdefault(event, [])
for e in entries:
    if any(script in h.get("command", "") for h in e.get("hooks", [])):
        print("present")
        sys.exit(0)
entry = {"hooks": [{"type": "command", "command": hook}]}
if matcher:
    entry["matcher"] = matcher
entries.append(entry)
with open(path, "w") as f:
    json.dump(settings, f, indent=2)
    f.write("\n")
print("added")
PYEOF
      ) || { warn "hook registration $script/$event failed — settings.json unreadable or invalid JSON"; continue; }
      if [[ "$result" == "present" ]]; then
        info "hook registration $script → $event (already in settings.json)"
        uptodate=$((uptodate + 1))
      else
        ok "hook registration $script → $event${matcher:+ ($matcher)} added to settings.json"
        added=$((added + 1))
      fi
    done
  fi
fi

# --- inject / update CLAUDE.md fragment -------------------------------------

step "Updating $CLAUDE_DIR/CLAUDE.md"
claude_md="$CLAUDE_DIR/CLAUDE.md"
fragment="$STAGE/CLAUDE.md.fragment"
[[ -f "$fragment" ]] || fail "fragment missing at $fragment"

fragment_sha=$(sha_file "$fragment")

block_content() {
  # Extract lines *between* the markers (exclusive), preserving exact bytes.
  awk -v s="$START_MARKER" -v e="$END_MARKER" '
    $0 == s { in_block = 1; next }
    $0 == e { in_block = 0; next }
    in_block { print }
  ' "$1"
}

if [[ ! -f "$claude_md" ]]; then
  {
    echo "$START_MARKER"
    cat "$fragment"
    echo "$END_MARKER"
  } > "$claude_md"
  manifest_set "CLAUDE.md.block" "$fragment_sha"
  ok "CLAUDE.md (created with groundskeeper block)"
  added=$((added + 1))
elif ! grep -qF "$START_MARKER" "$claude_md"; then
  {
    echo ""
    echo "$START_MARKER"
    cat "$fragment"
    echo "$END_MARKER"
  } >> "$claude_md"
  manifest_set "CLAUDE.md.block" "$fragment_sha"
  ok "CLAUDE.md block (appended)"
  added=$((added + 1))
else
  current_block_sha=$(block_content "$claude_md" | sha_stdin)

  if [[ "$current_block_sha" == "$fragment_sha" ]]; then
    manifest_set "CLAUDE.md.block" "$fragment_sha"
    info "CLAUDE.md block (up to date)"
    uptodate=$((uptodate + 1))
  elif [[ "$MODE" == "force" ]]; then
    replace_block_in_claude_md=1
  elif [[ "$MODE" == "install" ]]; then
    skip "CLAUDE.md block (exists — keeping your copy; use --update or --force to refresh)"
    kept=$((kept + 1))
  else
    # update mode
    if recorded_block_sha=$(manifest_get "CLAUDE.md.block"); then
      if [[ "$current_block_sha" == "$recorded_block_sha" ]]; then
        replace_block_in_claude_md=1
      else
        warn "CLAUDE.md block (locally modified — keeping your copy; use --force to overwrite)"
        preserved=$((preserved + 1))
      fi
    else
      warn "CLAUDE.md block (no manifest record — keeping your copy; use --force to overwrite)"
      preserved=$((preserved + 1))
    fi
  fi

  if [[ "${replace_block_in_claude_md:-0}" == "1" ]]; then
    tmp=$(mktemp)
    awk -v s="$START_MARKER" -v e="$END_MARKER" -v frag="$fragment" '
      BEGIN { while ((getline line < frag) > 0) frag_lines = frag_lines line "\n" }
      $0 == s { print; printf "%s", frag_lines; in_block = 1; next }
      $0 == e { print; in_block = 0; next }
      !in_block { print }
    ' "$claude_md" > "$tmp"
    cat "$tmp" > "$claude_md"; rm -f "$tmp"
    manifest_set "CLAUDE.md.block" "$fragment_sha"
    if [[ "$MODE" == "force" ]]; then
      warn "CLAUDE.md block (overwritten — --force)"
      forced=$((forced + 1))
    else
      ok "CLAUDE.md block (updated)"
      updated=$((updated + 1))
    fi
  fi
fi

# --- plugin dependencies (marketplace) ---------------------------------------
#
# A complete environment includes the plugins the playbooks layer on. Every
# claim below is probed, not assumed: "installed" means the plugin shows up
# in `claude plugin list` after the command ran.

missing_plugins=()

plugin_installed() {
  claude plugin list 2>/dev/null | grep -qi "$1"
}

# Installed version of a plugin, as `claude plugin list` prints it, or "".
plugin_version() {
  claude plugin list 2>/dev/null \
    | awk -v p="$1@" 'index($0, p) { f = 1; next } f && /Version:/ { print $2; exit }'
}

# Compare the installed version to the one these playbooks were checked
# against, and say so when they differ. A record, not a gate.
report_tested_version() {
  local plugin="$1" tested="$2" have
  [[ -n "$tested" ]] || return 0
  have=$(plugin_version "$plugin")
  if [[ -z "$have" ]]; then
    info "plugin $plugin: installed version unknown (tested against $tested)"
  elif [[ "$have" != "$tested" ]]; then
    warn "plugin $plugin is $have; these playbooks were last checked against $tested — read its release notes before trusting the pairing"
  else
    info "plugin $plugin $have matches the tested version"
  fi
}

marketplace_configured() {
  claude plugin marketplace list 2>/dev/null | grep -qi "$1"
}

if [[ "$INSTALL_PLUGINS" == "0" ]]; then
  step "Plugin dependencies (skipped — --no-plugins)"
  for dep in "${PLUGIN_DEPS[@]}"; do
    IFS='|' read -r plugin _ _ <<< "$dep"
    skip "$plugin (not checked)"
  done
elif ! command -v claude >/dev/null 2>&1; then
  step "Plugin dependencies"
  warn "claude CLI not on PATH — cannot install marketplace plugins"
  for dep in "${PLUGIN_DEPS[@]}"; do
    IFS='|' read -r plugin _ _ <<< "$dep"
    missing_plugins+=("$dep")
  done
else
  step "Installing plugin dependencies"
  for dep in "${PLUGIN_DEPS[@]}"; do
    IFS='|' read -r plugin mkt_name mkt_src tested <<< "$dep"

    if plugin_installed "$plugin"; then
      if [[ "$UPDATE_PLUGINS" == "1" ]]; then
        if claude plugin update "$plugin@$mkt_name" >/dev/null 2>&1; then
          ok "plugin $plugin (updated — --update-plugins)"
          updated=$((updated + 1))
        else
          warn "plugin $plugin (installed, but update failed — try: claude plugin update $plugin@$mkt_name)"
          uptodate=$((uptodate + 1))
        fi
      else
        info "plugin $plugin (already installed; not updated — pass --update-plugins to update it)"
        uptodate=$((uptodate + 1))
      fi
      report_tested_version "$plugin" "$tested"
      continue
    fi

    if ! marketplace_configured "$mkt_name"; then
      if claude plugin marketplace add "$mkt_src" >/dev/null 2>&1; then
        ok "marketplace $mkt_name (added from $mkt_src)"
      else
        warn "marketplace $mkt_name — failed to add from $mkt_src"
        missing_plugins+=("$dep")
        continue
      fi
    fi

    if claude plugin install "$plugin@$mkt_name" >/dev/null 2>&1 && plugin_installed "$plugin"; then
      ok "plugin $plugin (installed)"
      added=$((added + 1))
      report_tested_version "$plugin" "$tested"
    else
      warn "plugin $plugin — install failed"
      missing_plugins+=("$dep")
    fi
  done
fi

# --- summary ----------------------------------------------------------------

total=$((added + updated + uptodate + kept + preserved + forced))

echo
case "$MODE" in
  install) echo "${BOLD}${GREEN}Groundskeeper installed.${RESET}" ;;
  update)  echo "${BOLD}${GREEN}Groundskeeper updated.${RESET}" ;;
  force)   echo "${BOLD}${YELLOW}Groundskeeper force-overwritten.${RESET}" ;;
esac
echo
echo "  Total shipped items checked: ${BOLD}$total${RESET}"
echo "  ${GREEN}new:${RESET}         $added    (newly installed)"
echo "  ${GREEN}updated:${RESET}     $updated    (refreshed from upstream)"
echo "  ${BLUE}up-to-date:${RESET}  $uptodate    (matched upstream — no action)"
echo "  ${DIM}kept:${RESET}        $kept    (exists, not refreshed — use --update)"
echo "  ${YELLOW}preserved:${RESET}   $preserved    (locally modified — keeping yours)"
echo "  ${RED}forced:${RESET}      $forced    (overwritten by --force)"
echo
echo "Manifest: $MANIFEST"
echo
echo "Next steps:"
echo "  - Restart Claude Code to pick up changes."
echo "  - Read $CLAUDE_DIR/playbooks/INDEX.md for the task-to-playbook map."
if [[ ${#missing_plugins[@]} -gt 0 ]]; then
  echo "  - ${YELLOW}${BOLD}Companion plugin not installed${RESET} — four playbooks point at its skills"
  echo "    (see $CLAUDE_DIR/playbooks/prereqs.md). Install manually:"
  for dep in "${missing_plugins[@]}"; do
    IFS='|' read -r plugin mkt_name mkt_src _ <<< "$dep"
    echo "      claude plugin marketplace add $mkt_src"
    echo "      claude plugin install $plugin@$mkt_name"
  done
fi
echo
if [[ "$MODE" == "install" && $kept -gt 0 ]]; then
  echo "To refresh kept files:"
  echo "  Re-run with ${BOLD}--update${RESET} to refresh files you haven't modified."
  echo "  Re-run with ${BOLD}--force${RESET} to overwrite everything (destructive)."
  echo
fi
if [[ "$MODE" == "update" && $preserved -gt 0 ]]; then
  echo "To overwrite preserved (locally-modified) files:"
  echo "  Re-run with ${BOLD}--force${RESET} — this will discard your local changes."
  echo
fi
