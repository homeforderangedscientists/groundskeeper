---
name: trust-boundaries
description: Use before any destructive or hard-to-reverse action — force-push, delete, drop, history rewrite, remote branch deletion, prod deploy, DNS/TTL/redirect changes — and whenever credentials or secrets are handled in-session. Blast-radius matching, scoped authorization, investigate-don't-delete, secrets hygiene, pre-registered challenges to non-negotiables.
---

# Trust Boundaries

Load `~/.claude/playbooks/trust-boundaries.md` for the full playbook, including the blast-radius reference table.

Verification tells you the work is correct. Trust boundaries tell you whether you had the authority to do it at all. Get the technical layer right and the political one wrong and you ship a verified force-push to main.

## Apply when

- About to run anything from the Large or Irreversible blast-radius rows: merge to main, deploy, `git push --force`, `DROP TABLE`, remote branch deletion, `rm -rf` beyond the working tree, publishing a release
- About to touch a lever that's undoable in principle but permanent in practice: DNS TTLs, HSTS preload, permanent redirects, published package names, retention policies
- An obstacle appeared (unexpected file, lock, branch, container) and deleting it would make the error go away
- A credential or secret is about to be read, set, or verified in-session
- A proposal touches a load-bearing commitment ("no AI in the response path", "anonymous by design")

## The rules

1. **Match the action to its blast radius.** The test is recovery time, not command length. Local and reversible — run it. Shared, hard to reverse, visible to others — state what's about to happen, name what becomes unrecoverable, and wait for explicit yes.
2. **Authorization is scoped, not blanket.** "Yes, push" once is not "yes, push" forever. Every risky action is its own decision unless durable instructions (instructions file, `settings.json` permissions, an explicit skill) say otherwise.
3. **Investigate, don't delete.** Unexpected state is usually in-progress work. `git reset --hard`, `rm -rf`, `--no-verify`, `git clean -fd` are last resorts. If you can't say *why* deleting is safe, it isn't. Investigation depth follows blast radius.
4. **Secrets never transit the transcript.** Pipe from the secret manager's CLI through shell variables; verify properties (`wc -c`), never values. If a secret does transit, rotate it.
5. **Before touching a non-negotiable, write down what would change your mind** — measurable thresholds, pre-registered before evidence is gathered.

## Enforced layer

The groundskeeper install registers hooks that make the worst cases "can't" at the harness layer, not "shouldn't" at the prompt layer: `trust-boundaries-guard.sh` (PreToolUse) hard-blocks bare force-pushes, remote-branch deletion, and catastrophic `rm -rf` targets; `secrets-guard.sh` (PreToolUse) blocks literal credential tokens in commands, enforcing rule 4's highest-confidence case. A hook blocking a command is not an obstacle to route around: it means the action needs the human to run it deliberately — and a blocked secret means the value may already be in the transcript, so say so.
