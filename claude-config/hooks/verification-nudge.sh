#!/usr/bin/env python3
"""Groundskeeper verification nudge (Stop hook).

"Evidence before assertions" (verification.md), enforced for the loudest
case: the assistant's final message makes a completion/verification claim
("tests pass", "deploy succeeded", "bug is fixed") in a turn where NO tool
ran at all. That combination means the claim cannot be backed by anything
in this turn — prose where a probe should be.

Deliberately narrow, in order of precedence:
  - stop_hook_active set -> exit 0 (loop safeguard: nudge once, never twice)
  - any tool_use since the last user message -> exit 0 (evidence may exist;
    judging its *quality* is verification-semantics' job, not a regex's)
  - no claim phrase in the final text -> exit 0
Everything else fails OPEN on parse errors. Backstop, not a judge.

Probe (expects "nudge" on stderr, exit 2):
  see groundskeeper-doctor, probe 5 — builds a two-line fake transcript.
"""
import json
import re
import sys

CLAIM = re.compile(
    r"(all tests pass|tests? (are )?passing|tests pass\b"
    r"|deploy(ment)? succeeded|deployed successfully"
    r"|bug is fixed|issue is fixed|works as expected"
    r"|feature (now )?works|verified (locally|in staging|in production)"
    r"|everything (is )?(now )?work(s|ing))",
    re.IGNORECASE)


def entries(path):
    with open(path) as f:
        for line in f:
            line = line.strip()
            if line:
                try:
                    yield json.loads(line)
                except Exception:
                    continue


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    if data.get("stop_hook_active"):
        sys.exit(0)
    path = data.get("transcript_path")
    if not path:
        sys.exit(0)

    turn = []          # assistant entries since the last real user message
    try:
        for e in entries(path):
            etype = e.get("type")
            content = (e.get("message") or {}).get("content") or []
            if isinstance(content, str):
                content = [{"type": "text", "text": content}]
            if etype == "user":
                # tool_result entries are user-typed; a *real* user message
                # (any text, no tool_result blocks) resets the turn
                if content and not any(
                        b.get("type") == "tool_result" for b in content
                        if isinstance(b, dict)):
                    turn = []
            elif etype == "assistant":
                turn.append(content)
    except Exception:
        sys.exit(0)

    if not turn:
        sys.exit(0)
    ran_tools = any(
        isinstance(b, dict) and b.get("type") == "tool_use"
        for content in turn for b in content)
    if ran_tools:
        sys.exit(0)
    final_text = " ".join(
        b.get("text", "") for b in turn[-1] if isinstance(b, dict))
    if not CLAIM.search(final_text):
        sys.exit(0)

    sys.stderr.write(
        "Verification nudge: this message claims something works, passes, or "
        "succeeded, but no command ran this turn — the claim has no evidence "
        "behind it here. Either run the verifying command now and paste its "
        "output, or restate the claim as unverified (e.g. \"should pass — "
        "not re-verified this turn\"). Evidence before assertions. "
        "See ~/.claude/playbooks/verification.md.\n")
    sys.exit(2)


if __name__ == "__main__":
    main()
