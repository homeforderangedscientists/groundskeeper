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

Probe: see groundskeeper-doctor, probe 6.
"""
import json
import os
import sys
import time

WRITE_TOOLS = {"write", "edit", "notebookedit", "multiedit", "apply_patch"}
DISPATCH_KEYS = ("subagent_type", "agent_type", "agent", "name")


def ledger_path():
    override = os.environ.get("GK_ROLE_LEDGER")
    if override:
        return override
    for home in ("~/.claude", "~/.codex"):
        d = os.path.expanduser(home)
        if os.path.isdir(d):
            return os.path.join(d, "role-routing.jsonl")
    return os.path.expanduser("~/.claude/role-routing.jsonl")


def is_edit(tool, ti):
    if tool in WRITE_TOOLS and ti.get("file_path"):
        return True
    cmd = ti.get("command")
    if isinstance(cmd, str) and "*** Begin Patch" in cmd:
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
        rec = {
            "session_id": data.get("session_id") or "unknown",
            "kind": kind,
            "ts": time.time(),
        }
        path = ledger_path()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a") as f:
            f.write(json.dumps(rec) + "\n")
    except Exception:
        pass
    sys.exit(0)


if __name__ == "__main__":
    main()
