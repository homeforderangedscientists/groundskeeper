#!/usr/bin/env python3
"""Groundskeeper secrets guard (PreToolUse hook).

"Secrets never transit the transcript" (trust-boundaries.md), enforced for
the highest-confidence case: a literal credential typed into a Bash command.
Matches known-prefix token formats only — high precision over recall, because
a guard that cries wolf gets disabled. Env-var indirection ("$API_KEY") is
fine and encouraged; that's the pattern this guard pushes you toward.

Exit 2 blocks; parse failures fail OPEN (backstop, not sandbox). If a secret
already transited the transcript, blocking the command is not enough: rotate it.

Matches on payload shape, not tool name, so the same script guards Claude
Code's `Bash` and Codex's `shell` / `unified_exec` (argv form included).

Probe:
  echo '{"tool_name":"Bash","tool_input":{"command":"curl -H \"x: ghp_0123456789abcdefghijklmnopqrstuvwxyz\""}}' \
    | ~/.claude/hooks/secrets-guard.sh   # expect exit 2
"""
import json
import re
import sys

PATTERNS = [
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----", "private key material"),
    (r"\bAKIA[0-9A-Z]{16}\b", "AWS access key id"),
    (r"\bghp_[A-Za-z0-9]{36,}\b", "GitHub personal access token"),
    (r"\bgho_[A-Za-z0-9]{36,}\b", "GitHub OAuth token"),
    (r"\bgithub_pat_[A-Za-z0-9_]{22,}\b", "GitHub fine-grained PAT"),
    (r"\bsk-ant-[A-Za-z0-9_-]{20,}\b", "Anthropic API key"),
    (r"\bsk-proj-[A-Za-z0-9_-]{20,}\b", "OpenAI project key"),
    (r"\bxox[baprs]-[A-Za-z0-9-]{10,}\b", "Slack token"),
    (r"\bglpat-[A-Za-z0-9_-]{20,}\b", "GitLab personal access token"),
    (r"\bAIza[0-9A-Za-z_-]{35}\b", "Google API key"),
    (r"\bnpm_[A-Za-z0-9]{36,}\b", "npm token"),
]


def command_string(data):
    """Pull a shell command out of the payload without trusting the tool name.

    Claude Code calls its shell tool `Bash`; Codex calls its `shell` /
    `unified_exec` and may pass argv instead of a string. Keying off the
    payload shape rather than the tool name keeps one script correct in both
    harnesses — and a guard that silently no-ops because it was watching for
    a tool name the harness never emits is worse than no guard, because you
    believe you're covered. Anything without a command reads as "" -> allow.
    """
    tool_input = data.get("tool_input")
    if not isinstance(tool_input, dict):
        return ""
    command = tool_input.get("command")
    if isinstance(command, str):
        return command
    if isinstance(command, list):
        return " ".join(str(part) for part in command)
    return ""


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    command = command_string(data)
    if not command:
        sys.exit(0)
    for pattern, label in PATTERNS:
        if re.search(pattern, command):
            sys.stderr.write(
                f"Blocked by secrets guard: the command contains a literal "
                f"{label}.\n"
                "Secrets never transit the transcript — the session is logged, "
                "persisted, and sometimes shared. Reference the secret through "
                "an environment variable or the secret manager's CLI instead "
                "(and verify properties, not values: `wc -c`, not `echo`). "
                "If this value was real, it is now in the transcript: rotate it. "
                "See ~/.claude/playbooks/trust-boundaries.md.\n")
            sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
