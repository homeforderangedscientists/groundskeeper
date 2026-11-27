#!/usr/bin/env python3
"""Groundskeeper role-routing ledger (PreToolUse hook).

Records two facts per session so the Stop nudge can ask one question:
did this session edit several files without any independent review?

Detection is by PAYLOAD SHAPE, never by tool name alone (precedent: the
guards fixed in 117d744). A tool renamed in either harness must degrade to
a miss, never to a false pass.

  edit   — Claude: tool_input carries file_path and the tool writes
           Codex:  tool_input.command carries an apply_patch envelope
  review — any of three shapes, because the rule is "one independent
           review", not "this one reviewer":
             * a dispatch whose AGENT TYPE names a reviewer role (gk-reviewer,
               groundskeeper:gk-reviewer, code-reviewer): the type, under
               either harness's key (subagent_type / agent_type), split into
               tokens, has a token "review" or "reviewer". Only the type is
               read. A free-text name or description that mentions review
               ("fix-review-comments") is an implementer, not a reviewer.
             * the harness's built-in diff review invoked as a skill
               (code-review, security-review), exact names
             * a shell command in which some pipeline segment runs the other
               vendor's CLI (`codex` or `claude`) and asks it to review a
               diff, change, branch, commit, or PR

           All three are heuristics on purpose-built shapes. The expensive
           error is a false review, which silences the nudge, so each shape
           is narrow: when in doubt it records nothing.

Each edit record carries a short hash of the file path (never the path), so
the nudge can count distinct files. A patch envelope with no single path
counts as one file.

Why PreToolUse and not the transcript: Codex runs code_mode_host by default,
so in the transcript a file edit appears as a custom_tool_call named `exec`
with the real operation inside a JavaScript string. The PreToolUse payload
delivers the unwrapped tool name instead.

Always exits 0. This hook observes; it never blocks.

Probe: see groundskeeper-doctor, probe 7.
"""
import hashlib
import json
import os
import re
import sys
import time

WRITE_TOOLS = {"write", "edit", "notebookedit", "multiedit", "apply_patch"}
DISPATCH_KEYS = ("subagent_type", "agent_type")
REVIEW_ASK = re.compile(
    r"\breview(?:ing)?\b[^|;&]{0,40}?\b(diff|changes?|branch|commits?|pr|pull request|patch)\b",
    re.IGNORECASE)
PATH_KEYS = ("file_path", "notebook_path")
REVIEW_SKILLS = {"code-review", "security-review"}
REVIEW_CLIS = {"codex", "claude"}


def ledger_path():
    """Resolve the ledger path, or None if it cannot be determined.

    GK_ROLE_LEDGER wins if set (the probes depend on this). Next,
    CLAUDE_PLUGIN_DATA: when this hook ships inside a Claude Code plugin the
    harness exports that directory to the hook process, and it is the only
    location that survives a plugin update — the script's own directory is
    replaced on every update, and a ledger stored there would be silently
    truncated. Otherwise (a copy-install) the
    ledger lives beside the hook's own install location: this script is
    installed to <HOME>/hooks/role-routing-ledger.sh (either ~/.claude or
    ~/.codex), so its ledger belongs at <HOME>/role-routing.jsonl — the
    parent of the directory containing this script. This must NOT be
    resolved by probing which of ~/.claude / ~/.codex exist on disk: on a
    machine where both happen to exist, that always resolves to ~/.claude
    regardless of which harness is actually running the hook, making
    ~/.claude load-bearing for a Codex-only install.

    If __file__/dirname resolution raises, there is no safe harness-neutral
    fallback — hardcoding ~/.claude here would make it load-bearing on a
    Codex-only machine (it would even get created via makedirs). So this
    returns None instead, and callers must treat None as "do nothing".
    Must match role-routing-nudge.sh's resolution exactly, or the nudge
    silently never fires.
    """
    override = os.environ.get("GK_ROLE_LEDGER")
    if override:
        return override
    plugin_data = os.environ.get("CLAUDE_PLUGIN_DATA")
    if plugin_data:
        return os.path.join(plugin_data, "role-routing.jsonl")
    try:
        script = os.path.abspath(__file__)
        hooks_dir = os.path.dirname(script)
        home = os.path.dirname(hooks_dir)
        if home:
            return os.path.join(home, "role-routing.jsonl")
    except Exception:
        pass
    return None


def is_edit(tool, ti):
    if tool in WRITE_TOOLS and any(ti.get(k) for k in PATH_KEYS):
        return True
    # A real Codex apply_patch payload IS the patch — the envelope opens the
    # string. A shell command that merely mentions "*** Begin Patch" (a grep,
    # an echo, a probe of this very hook) has it embedded, and matching that
    # records an edit nobody made. Spurious nudges are not harmless: a backstop
    # that cries wolf gets tuned out, and the belief that you are covered
    # outlives the signal.
    cmd = ti.get("command")
    if isinstance(cmd, str):
        stripped = cmd.lstrip()
        # Bare payload: the command IS the patch.
        if stripped.startswith("*** Begin Patch"):
            return True
        # Shell invocation: `apply_patch <<'EOF' … *** Begin Patch …`. Keyed on
        # the command's own first token, not on tool_name — still shape, not
        # name. A grep or echo mentioning the envelope leads with `grep`/`echo`
        # and is correctly ignored. Missing a real edit is worse than a
        # spurious nudge: no record means no nudge at all.
        if "*** Begin Patch" in stripped:
            first = stripped.split(None, 1)[0] if stripped.split() else ""
            if os.path.basename(first) == "apply_patch":
                return True
    return False


def is_review(tool, ti):
    # 1. A dispatch to a reviewer role, bare or plugin-namespaced.
    # Whole-token match, not substring: "preview-builder" contains "review"
    # and is not a reviewer. A false "review" is the expensive error here —
    # it silences the nudge for the rest of the session.
    for key in DISPATCH_KEYS:
        val = ti.get(key)
        if isinstance(val, str):
            tokens = set(re.split(r"[^a-z0-9]+", val.lower()))
            if tokens & {"review", "reviewer"}:
                return True
    # 2. The harness's built-in diff review, invoked as a skill. Exact names
    # only (after any plugin namespace): a skill that merely *talks about*
    # requesting review is not itself a review.
    skill = ti.get("skill")
    if isinstance(skill, str) and skill.rsplit(":", 1)[-1] in REVIEW_SKILLS:
        return True
    # 3. A review handed to the other vendor's CLI. Keyed on the command's
    # own first token, same reasoning as apply_patch below: a grep that
    # mentions "codex review" leads with `grep` and is correctly ignored.
    cmd = ti.get("command")
    if isinstance(cmd, list):
        cmd = " ".join(str(c) for c in cmd)
    if isinstance(cmd, str):
        # Any segment of a pipeline or chain may be the CLI call:
        # `git diff main | codex exec -s read-only "Review this diff"`.
        for segment in re.split(r"\|\||&&|[|;]", cmd):
            parts = segment.strip().split()
            if not parts or os.path.basename(parts[0]) not in REVIEW_CLIS:
                continue
            # The segment must ASK for a review of a change, not merely
            # contain the word: `codex exec "implement the fixes from the
            # review"` and `claude plugin install pr-review-toolkit` are not
            # reviews.
            if REVIEW_ASK.search(segment):
                return True
    return False


def file_tag(ti):
    """Short hash of the edited path, so distinct files can be counted
    without the ledger ever holding a path."""
    for key in PATH_KEYS:
        path = ti.get(key)
        if isinstance(path, str) and path:
            return hashlib.sha1(path.encode("utf-8", "replace")).hexdigest()[:8]
    return None


def main():
    try:
        data = json.load(sys.stdin)
        ti = data.get("tool_input") or {}
        if not isinstance(ti, dict):
            sys.exit(0)
        tool = str(data.get("tool_name") or "").lower()
        kind = None
        if is_review(tool, ti):
            kind = "review"
        elif is_edit(tool, ti):
            kind = "edit"
        if not kind:
            sys.exit(0)
        path = ledger_path()
        if not path:
            sys.exit(0)
        rec = {
            "session_id": data.get("session_id") or "unknown",
            "kind": kind,
            "ts": time.time(),
        }
        if kind == "edit":
            tag = file_tag(ti)
            if tag:
                rec["f"] = tag
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a") as f:
            f.write(json.dumps(rec) + "\n")
    except Exception:
        pass
    sys.exit(0)


if __name__ == "__main__":
    main()
