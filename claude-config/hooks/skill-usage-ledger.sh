#!/usr/bin/env python3
"""Groundskeeper skill-usage ledger (registered under TWO events).

Skills fire through two disjoint paths, and each needs its own ear:
  - model-initiated -> Skill tool call   -> PreToolUse (matcher: Skill)
  - user-initiated  -> "/name" prompt    -> UserPromptSubmit (no Skill
    tool call ever happens; the harness expands the skill directly —
    a ledger listening only to PreToolUse counts zero user invocations)

Appends one JSONL line per firing to ~/.claude/skill-usage.jsonl:
  {"ts", "skill", "source": "model"|"user", "cwd", "session_id"}

User-path caveat: any leading "/word" is logged, including built-in
commands (/help, /config) — filter at aggregation time; names tell.
Never logs skill args, prompt bodies, or content. Prints nothing
(UserPromptSubmit stdout would be injected into context). Observation
must never block: every path exits 0.

Aggregate:
  python3 -c "import json,collections; c=collections.Counter(json.loads(l)['skill'] for l in open('$HOME/.claude/skill-usage.jsonl')); [print(f'{n:5d}  {s}') for s,n in c.most_common()]"
"""
import datetime
import json
import os
import re
import sys


def extract(data):
    if data.get("tool_name") == "Skill":
        skill = (data.get("tool_input") or {}).get("skill")
        return (skill, "model") if skill else None
    prompt = data.get("prompt")
    if isinstance(prompt, str):
        m = re.match(r"\s*/([A-Za-z0-9:_.-]+)", prompt)
        if m:
            return (m.group(1), "user")
    return None


def main():
    try:
        data = json.load(sys.stdin)
        hit = extract(data)
        if not hit:
            return
        skill, source = hit
        line = {
            "ts": datetime.datetime.now(datetime.timezone.utc)
                  .isoformat(timespec="seconds"),
            "skill": skill,
            "source": source,
            "cwd": data.get("cwd", ""),
            "session_id": data.get("session_id", ""),
        }
        with open(os.path.expanduser("~/.claude/skill-usage.jsonl"), "a") as f:
            f.write(json.dumps(line) + "\n")
    except Exception:
        pass


if __name__ == "__main__":
    main()
    sys.exit(0)
