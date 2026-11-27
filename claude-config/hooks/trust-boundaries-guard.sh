#!/usr/bin/env python3
"""Groundskeeper trust-boundaries guard (PreToolUse hook).

Hard-blocks the worst of the Irreversible blast-radius row so they are
"can't" at the harness layer, not "shouldn't" at the prompt layer:

  - git push --force / -f / --mirror (not --force-with-lease)
  - git push --delete / -d, or a bare deletion refspec (git push origin :branch)
  - rm -rf aimed at /, ~, $HOME, .git, *, or ..

Everything subtler stays a judgment call — that's what the trust-boundaries
playbook is for. Exit 2 blocks the tool call; stderr goes to the agent.
Parse failures fail OPEN (exit 0): this is a backstop, not a sandbox.

Registered by the plugin's hooks/hooks.json; or installed to ~/.claude/hooks/
and registered in settings.json by install.sh; or to ~/.codex/hooks/ and
hooks.json by install-codex.sh. Probe it (groundskeeper-doctor, probe 5):

  echo '{"tool_name":"Bash","tool_input":{"command":"git push -f"}}' \
    | <install root>/hooks/trust-boundaries-guard.sh   # expect exit 2
"""
import json
import os
import re
import shlex
import sys

RM_FORBIDDEN = {"/", "/*", "~", "~/", "~/*", "$HOME", "$HOME/", "$HOME/*",
                ".git", ".git/", "*", ".."}


# git global options that consume the next token (the `--opt=value` spellings
# are a single token and need no entry).
GIT_OPTS_WITH_VALUE = {"-C", "-c", "--git-dir", "--work-tree", "--namespace",
                       "--config-env", "--super-prefix"}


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


def segments(command):
    """Split a shell command on separators; token-split each segment."""
    for seg in re.split(r"&&|\|\||[;|\n]", command):
        try:
            tokens = shlex.split(seg)
        except ValueError:
            tokens = seg.split()
        if tokens:
            yield tokens


def check_git_push(tokens):
    if "git" not in tokens:
        return None
    # Skip git's global options to find the subcommand: `git -C dir push -f`
    # and `git -c k=v push -f` are the same push, and the first is how an
    # agent working outside its cwd usually spells it.
    i = tokens.index("git") + 1
    while i < len(tokens) and tokens[i].startswith("-"):
        i += 2 if tokens[i] in GIT_OPTS_WITH_VALUE else 1
    if i >= len(tokens) or tokens[i] != "push":
        return None
    args = tokens[i + 1:]
    for a in args:
        if a in ("--force", "-f", "--mirror"):
            return f"git push {a}"
        if a in ("--delete", "-d"):
            return f"git push {a} (remote branch deletion)"
        if re.fullmatch(r":[^:\s]+", a):
            return f"git push deletion refspec ({a})"
    return None


def check_rm(tokens):
    if "rm" not in tokens:
        return None
    args = tokens[tokens.index("rm") + 1:]
    flags = [a for a in args if a.startswith("-")]
    letters = "".join(flags).lower()
    if not ("r" in letters and "f" in letters):
        return None
    home = os.path.expanduser("~")
    for target in (a for a in args if not a.startswith("-")):
        expanded = os.path.expanduser(target)
        if (target in RM_FORBIDDEN
                or expanded.rstrip("/") in (home, "")
                or target.rstrip("/").endswith("/.git")):
            return f"rm -rf {target}"
    return None


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    command = command_string(data)
    if not command:
        sys.exit(0)
    for tokens in segments(command):
        hit = check_git_push(tokens) or check_rm(tokens)
        if hit:
            sys.stderr.write(
                f"Blocked by trust-boundaries guard: {hit}.\n"
                "This is the Irreversible blast-radius row — the guard makes it "
                "\"can't\" at the harness layer. Do not route around it. State "
                "what you wanted to do and why, and ask the user to run it "
                "deliberately (or use --force-with-lease for pushes where a "
                "lease is what you actually need). "
                "See the trust-boundaries playbook.\n")
            sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
