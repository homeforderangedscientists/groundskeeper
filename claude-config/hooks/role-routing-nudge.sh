#!/usr/bin/env python3
"""Groundskeeper role-routing nudge (Stop hook).

Asks one question at turn end: did this session edit files without ever
dispatching gk-reviewer? If so, the tier split declared by the two-model-loop
skill did not actually happen this turn.

Reads the ledger written by role-routing-ledger.sh rather than parsing the
transcript, because the two harnesses' transcript schemas share nothing and
Codex wraps tool calls in code-mode JavaScript.

In order of precedence:
  - stop_hook_active set -> exit 0 (nudge once, never twice)
  - no ledger, or no edits this session -> exit 0
  - a review recorded this session -> exit 0
Everything else fails OPEN. Backstop, not a judge — it cannot tell whether
the review was any good, only whether one happened.

Probe: see groundskeeper-doctor, probe 7.
"""
import json
import os
import sys

MESSAGE = (
    "Role-routing nudge: this session edited files but never dispatched "
    "gk-reviewer. The two-model loop routes review to the planner tier "
    "precisely so the model that wrote the code is not the one certifying "
    "it. Either dispatch gk-reviewer with the diff and the plan now, or say "
    "explicitly that you are skipping review and why. "
    "See the two-model-loop skill.\n"
)


def ledger_path():
    """Resolve the ledger path, or None if it cannot be determined.

    GK_ROLE_LEDGER wins if set (the probes depend on this). Otherwise the
    ledger lives beside the hook's own install location: this script is
    installed to <HOME>/hooks/role-routing-nudge.sh (either ~/.claude or
    ~/.codex), so its ledger belongs at <HOME>/role-routing.jsonl — the
    parent of the directory containing this script. This must NOT be
    resolved by probing which of ~/.claude / ~/.codex exist on disk: on a
    machine where both happen to exist, that always resolves to ~/.claude
    regardless of which harness is actually running the hook, making
    ~/.claude load-bearing for a Codex-only install.

    If __file__/dirname resolution raises, there is no safe harness-neutral
    fallback — hardcoding ~/.claude here would make it load-bearing on a
    Codex-only machine. So this returns None instead, and the caller must
    treat None the same as "no ledger" (fail open, exit 0). Must match
    role-routing-ledger.sh's resolution exactly, or the nudge silently
    never fires.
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


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    if data.get("stop_hook_active"):
        sys.exit(0)
    session = data.get("session_id")
    if not session:
        sys.exit(0)
    path = ledger_path()
    if not path:
        sys.exit(0)
    edited = reviewed = False
    try:
        with open(path) as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    rec = json.loads(line)
                except Exception:
                    continue
                if rec.get("session_id") != session:
                    continue
                if rec.get("kind") == "edit":
                    edited = True
                elif rec.get("kind") == "review":
                    reviewed = True
    except Exception:
        sys.exit(0)

    if edited and not reviewed:
        sys.stderr.write(MESSAGE)
        sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
