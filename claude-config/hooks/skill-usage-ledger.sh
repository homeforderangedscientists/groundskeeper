#!/usr/bin/env python3
"""Groundskeeper skill-usage ledger (PreToolUse hook, matcher: Skill).

Appends one JSONL line per skill invocation to ~/.claude/skill-usage.jsonl:
  {"ts": "...", "skill": "...", "cwd": "...", "session_id": "..."}

Answers "which skills actually fire?" without anyone counting — the probe
behind the prune-what-never-fires pass at retro/edition time. Aggregate with:

  python3 -c "import json,sys,collections; c=collections.Counter(json.loads(l)['skill'] for l in open('$HOME/.claude/skill-usage.jsonl')); [print(f'{n:5d}  {s}') for s,n in c.most_common()]"

Deliberately records names and locations only — never skill args or content
(args can carry anything; the transcript is enough places for that to live).
Observation must never block: every path exits 0.
"""
import datetime
import json
import os
import sys


def main():
    try:
        data = json.load(sys.stdin)
        if data.get("tool_name") != "Skill":
            return
        skill = (data.get("tool_input") or {}).get("skill")
        if not skill:
            return
        line = {
            "ts": datetime.datetime.now(datetime.timezone.utc)
                  .isoformat(timespec="seconds"),
            "skill": skill,
            "cwd": data.get("cwd", ""),
            "session_id": data.get("session_id", ""),
        }
        ledger = os.path.expanduser("~/.claude/skill-usage.jsonl")
        with open(ledger, "a") as f:
            f.write(json.dumps(line) + "\n")
    except Exception:
        pass


if __name__ == "__main__":
    main()
    sys.exit(0)
