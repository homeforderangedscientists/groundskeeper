# Design: extract the agent-access cycle and the v3.13 incidents into groundskeeper

**Date:** 2026-12-20
**Status:** Approved 2026-12-20 ("Do it"). Amended the same day after independent review; see *As built*.

Items marked **[call]** are the author's proposals, not decisions Seth made.

## Intent

Proof of Learning shipped MCP + OAuth access for Claude (v3.14, v3.15) and, before
that, lived through three infrastructure lessons (v3.13, v3.13.1, v3.13.2). The
lessons sit in that repo's retros, operator guide, design doc and build ledger.
Groundskeeper is where lessons become rules an agent loads on the next project.
After this work, an agent asked to give another app agent access, or to switch on a
flagged feature on a server, loads rules that already contain what this cycle cost
to learn.

## Sources

In `../proof-of-learning`:

- `docs/v3.13-retrospective.md`, `v3.13.1-retrospective.md`, `v3.13.2-retrospective.md`
- `docs/v3.15-retrospective.md` (covers v3.14 and v3.15)
- `docs/agent-access.md` (operator guide, as corrected after the switch-on)
- `docs/superpowers/specs/2026-12-16-agent-access-mcp-oauth-design.md`
- `.superpowers/sdd/2026-12-16-agent-access-mcp-oauth/` (ledger, fix reports, security review)
- `docs/CHANGELOG.md` 3.13.0 to 3.15.0

## Goals

- A rule-first playbook for building agent access, in the existing format
  (imperative, `Why`, `How to apply`, dated pins).
- The rollout and server-honesty lessons added where deploy work already loads them.
- Dated gotchas with a check command each, as the gotchas file requires.
- The INDEX task map routes to all of it.

**Non-goals:** a narrative case study; changes to hooks, agents, evals or the
installer; anything in the proof-of-learning repo.

**Anti-goals:** rules that only make sense for Next.js, PM2 or `oidc-provider`
stated as general law (stack-bound facts go in gotchas with their binding);
restating a rule another playbook already holds (cross-reference instead, since a
restated rule drifted once already in `devops-deploy-and-health`).

## Approaches

| Approach | Trade-off | Result |
|---|---|---|
| A. Fold everything into existing playbooks | No new files; the MCP build rules have no natural home and would be scattered over four playbooks | Not chosen |
| **B. One new playbook + thin skill for agent access; rollout and incident rules into existing playbooks; gotchas into the gotchas file** | One new topic to maintain; each rule lands where its task already loads | **Proposed [call]** |
| C. One case-study document | Fastest to write; breaks the rule-first format and loads badly | Not chosen |

## What gets written

### 1. New playbook `claude-config/playbooks/agent-access.md`

Rules, each with Why / How to apply, pinned to this cycle:

- **Spike with the real client before designing around it.** Chat, a scheduled run,
  and a token renewal after the first hour; record client ids and scopes observed.
  A stand-in is a fair likeness, not the client.
- **Make the app safe for a second writer first, and ship that alone.** One set of
  domain functions taking a user and an actor, so ownership checks exist once;
  transactions, one lock order, stale-write refusal. Release it before the door.
- **Agents add, never overwrite.** Fill empty fields only; the person's words are
  stored exactly as sent; agent commentary is a separate, labelled record.
- **Refuse unknown input out loud.** Strict schemas; a dropped field reported as
  saved teaches the agent the field worked.
- **Bound everything an agent can send.** Count, length, depth, body size, and the
  size of the refusal. (Pin: 2.3 GB and a 62 MB reply from one call.)
- **Every write is retry-safe and logged.** Idempotency key per connection; the
  write and its log row commit together; the log never stores the person's text.
- **Scope per tool; check audience and revocation on every request.**
- **No open registration.** Client ID metadata documents from an allowlist; tokens
  opaque and stored hashed; no usable token in the database or logs; build public
  URLs from config, never request headers.
- **Race the off switch.** Disconnect must win against a concurrent refresh; test
  it concurrently. Revocation is immediate; what was saved stays, labelled.
- **Agent traffic gets its own limits, keyed on something the caller can't mint.**
  (Pin: 400 of 400 through a limiter keyed on client id.)
- **Read the library's lifetime defaults.** Grant and refresh expiry defaults
  decided whether a connection silently died at 14 days.
- **Text the tools return is data, and say so in the server instructions.**
  Cross-reference `trust-boundaries.md`.
- **Give the person a page:** what is connected, with what permissions, what it
  saved lately, and Disconnect.
- **Done is the real client doing the real thing in production**, then Disconnect
  and watch the next call fail.

### 2. Thin skill `claude-config/skills/agent-access/SKILL.md`

Trigger description, "Apply when", and an order of work that points at the
playbook and at `deploy-and-health.md` for the switch-on. Restates no rule. **[call]**

### 3. Additions to `deploy-and-health.md`

A new section, "Switching a feature on (flags, config, runbooks)":

- Ship it switched off; rehearse on, off, on. "Off works" says nothing about on.
- Prove how a setting reaches the running process before writing the runbook
  (reload vs rebuild; what a rollback brings back).
- A runbook marks every step it could not try as not checked.
- Secrets go into the env file without reaching the screen or shell history, and
  are validated with the same loader the deploy uses, before any deploy.
- With the feature on and a secret bad, refuse to start, and have preflight catch
  it first.
- **A config file the deploy doesn't install is documentation.** Diff the server
  against the repo; don't count an uninstalled layer as a defence; diff before you
  overwrite. (Pin: 297 days, five nginx commits never installed.)

And three rules under the existing deploy sections:

- Migrate after a successful build, snapshot immediately before, never swallow a
  migration failure.
- When a new gate needs a precondition the live system lacks, make the pipeline
  establish it; don't soften the gate.
- Saved state needs a restorer: prove "it comes back on its own" by taking it down
  once on purpose.

### 4. Additions to `verification.md` and `ci-and-release.md`

- `verification.md`: monitor the response a visitor receives before any component
  (extends "Health checks must check health"); a repair asserts the state it meant
  to change, not its exit code. Only where not already stated. **[call]**
- `ci-and-release.md`: rehearse CI with CI's own names (job names, database names);
  review a fix wave as hard as the bug it fixes.

### 5. Gotchas (numbered from 31, dated, with a check command)

- `pm2 save` without `pm2 startup` (check: `systemctl is-enabled pm2-<user>`)
- `pm2 list` as root spawns a decoy daemon
- systemd `Type=forking` unit fails while a hand-started daemon exists
- Next.js standalone copies `.env` at build time; a reload keeps the old one
- `certbot --keep-until-expiring` exits 0 without rewriting the stored authenticator
  (extends gotcha 26 or stands beside it, whichever reads cleaner)

The count line in `INDEX.md`, the gotchas skill description and the gotchas file
header ("thirty") change to match.

### 6. `INDEX.md`

One entry for `agent-access.md`, and two task-map rows: "Giving an agent access to
an app (MCP, OAuth)" and "Switching on a flagged feature or installing server
config".

### 7. `retros.md`

One line, if not already there: write the retro when the release ships, not when
the cycle feels finished.

## Constraints

- Playbook format and voice as in the existing files; no em dashes where the
  surrounding file avoids them; every pin dated and sourced to the retro it came from.
- The plugin manifest or installer file lists must pick up the new playbook and
  skill; the builder checks how files are enumerated and proves an install sees them.
- Nothing is committed until Seth asks.

## As built

Differences from the list above, after an independent review against the sources:

- "Rehearse on, off, on" is stated as the full proof, with the note that the case
  study prescribed it and skipped it at the real switch-on. It is not a hard rule.
- Three agent-access rules were added that the list lacks: the consent page in a
  real browser, the flag costing nothing when off, and reviewing the fix wave.
- "Migrate last" became "Migrate after the build, snapshot first", placed in the
  blue-green sequence, because the new color's smoke test needs the new schema.
- The two new deploy sections are marked as written from a self-managed host.
- `INDEX.md` gained three task rows, not two (the third: an outage nobody noticed).
- The `devops-deploy-and-health` and `devops-gotchas` skill descriptions gained
  triggers for the new material. Nothing measures whether they fire.
- Gotcha 31's check is read-only; the kill-and-start rehearsal is in the fix.

## Left to the builder

Exact wording, rule order, which existing rule each addition sits beside, and
whether a rule already stated elsewhere becomes a cross-reference instead.
