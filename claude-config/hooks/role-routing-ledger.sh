#!/usr/bin/env python3
"""Groundskeeper role-routing ledger (PreToolUse hook).

Records two facts per session so the Stop nudge can ask one question:
did this session edit files without dispatching gk-reviewer?

Detection is by PAYLOAD SHAPE, never by tool name alone (precedent: the
guards fixed in 117d744). A tool renamed in either harness must degrade to
a miss, never to a false pass.

  edit   — Claude: tool_input carries file_path and the tool writes
           Codex:  tool_input.command carries an apply_patch envelope
  review — a dispatch whose target names gk-reviewer, under either
           harness's key (subagent_type / agent_type)

Why PreToolUse and not the transcript: Codex runs code_mode_host by default,
so in the transcript a file edit appears as a custom_tool_call named `exec`
with the real operation inside a JavaScript string. The PreToolUse payload
delivers the unwrapped tool name instead.

Always exits 0. This hook observes; it never blocks.

Probe: see groundskeeper-doctor, probe 7.
"""
import json
import os
import sys
import time

WRITE_TOOLS = {"write", "edit", "notebookedit", "multiedit", "apply_patch"}
DISPATCH_KEYS = ("subagent_type", "agent_type", "agent", "name")


def ledger_path():
    """Resolve the ledger path, or None if it cannot be determined.

    GK_ROLE_LEDGER wins if set (the probes depend on this). Otherwise the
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
    if tool in WRITE_TOOLS and ti.get("file_path"):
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


def is_review_dispatch(ti):
    for key in DISPATCH_KEYS:
        val = ti.get(key)
        if isinstance(val, str) and "gk-reviewer" in val:
            return True
    return False


def main():
    try:
        data = json.load(sys.stdin)
        ti = data.get("tool_input") or {}
        if not isinstance(ti, dict):
            sys.exit(0)
        tool = str(data.get("tool_name") or "").lower()
        kind = None
        if is_review_dispatch(ti):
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
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a") as f:
            f.write(json.dumps(rec) + "\n")
    except Exception:
        pass
    sys.exit(0)


if __name__ == "__main__":
    main()
