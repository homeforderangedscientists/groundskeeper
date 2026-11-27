#!/usr/bin/env python3
"""Groundskeeper role-routing nudge (Stop hook).

Asks one question at turn end: did this session edit several files without
any independent review? Independent review is the one part of the two-model
loop that holds in every seat, so it is the one part worth a backstop.

"Several" is GK_REVIEW_MIN_FILES distinct files (default 4). The threshold is
a crude stand-in for the risk tiers in the-loop.md: a one-file fix is routine
work that does not owe anyone a review, and a nudge that fires on every typo
gets tuned out — at which point it protects nothing. Set it to 1 to restore
the old always-nudge behaviour.

"Review" is any of the shapes the ledger records: a reviewer-role dispatch,
the built-in /code-review or /security-review, or a review handed to the
other vendor's CLI. One independent review satisfies it; it does not ask for
a second. A review only counts if at least one edit came before it in the
session: a review of nothing, run before the work started, has not reviewed
the work. Edits made after a review (acting on its findings) do not re-arm
the nudge — that would nudge every session that did the right thing.

Reads the ledger written by role-routing-ledger.sh rather than parsing the
transcript, because the two harnesses' transcript schemas share nothing and
Codex wraps tool calls in code-mode JavaScript.

In order of precedence:
  - stop_hook_active set -> exit 0 (nudge once, never twice)
  - no ledger, or fewer than the threshold of distinct files edited -> exit 0
  - a review recorded this session -> exit 0
Everything else fails OPEN. Backstop, not a judge — it cannot tell whether
the review was any good, only whether one happened.

Probe: see groundskeeper-doctor, probe 7.
"""
import json
import os
import sys

MESSAGE = (
    "Review nudge: this session edited {n} files and no independent review "
    "was recorded. The model that wrote a change should not be the only one "
    "certifying it. Either get one review now — dispatch gk-reviewer with "
    "the diff and the plan, run the built-in /code-review, or hand the diff "
    "to the other vendor's CLI — or say explicitly that this was routine "
    "work and you are skipping review, and why. One review is enough; do "
    "not stack them. See the two-model-loop skill.\n"
)
DEFAULT_MIN_FILES = 4


def min_files():
    try:
        return max(1, int(os.environ.get("GK_REVIEW_MIN_FILES", "")))
    except ValueError:
        return DEFAULT_MIN_FILES


def ledger_path():
    """Resolve the ledger path, or None if it cannot be determined.

    GK_ROLE_LEDGER wins if set (the probes depend on this). Next,
    CLAUDE_PLUGIN_DATA (set by the harness when this hook ships inside a
    plugin; survives plugin updates). Otherwise the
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
    files = set()
    untagged = 0
    edits_seen = 0
    reviewed = False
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
                    edits_seen += 1
                    # Records without a file tag (patch envelopes, or lines
                    # written by an older ledger) each count as one file.
                    if rec.get("f"):
                        files.add(rec["f"])
                    else:
                        untagged += 1
                elif rec.get("kind") == "review" and edits_seen:
                    reviewed = True
    except Exception:
        sys.exit(0)

    n = len(files) + untagged
    if n >= min_files() and not reviewed:
        sys.stderr.write(MESSAGE.format(n=n))
        sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
