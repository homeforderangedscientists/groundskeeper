#!/usr/bin/env python3
"""Groundskeeper session context (SessionStart hook, plugin installs only).

A plugin cannot contribute a CLAUDE.md block, so the always-on rules that a
copy-install splices into ~/.claude/CLAUDE.md are delivered here instead:
this prints the same fragment, with the plugin's own path filled in, and the
harness adds SessionStart stdout to the session's context.

Not registered by install.sh or install-codex.sh — those write the fragment
into the instructions file, and delivering it twice would be noise.

Fails silent: no fragment, no output, exit 0. Context is a convenience; a
session must never fail to start because of it.
"""
import os
import sys


def main():
    root = os.environ.get("CLAUDE_PLUGIN_ROOT")
    if not root:
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    try:
        with open(os.path.join(root, "CLAUDE.md.fragment"), encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return
    sys.stdout.write(text.replace("${CLAUDE_PLUGIN_ROOT}", root))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass
    sys.exit(0)
