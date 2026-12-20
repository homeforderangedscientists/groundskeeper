# Agent Access

> Giving an AI agent a door into an app you run: an MCP server it calls, an OAuth sign-in the person approves, and a way to see and end the connection. The agent is a second writer in a house built for one, it retries, it loops, and it believes whatever your tools tell it. Build for that client, not for a polite one.

**Scope.** This is about *your app as the thing an agent connects to*. For acting on what tools return to me, see `trust-boundaries.md`. For switching the finished feature on in production, see `deploy-and-health.md` — *Switching a feature on*.

**Provenance.** Every rule here comes from one case study: a Next.js app that shipped MCP + OAuth access for Claude across two releases in December 2026 (`oidc-provider` 9.16, `mcp-handler` 2.6, hosted Claude and Claude Code as the clients). The rules are meant to outlive that stack; facts that are only true of it are marked *Bound to*. Recorded 2026-12-20.

## Before building

### Spike with the real client before designing around it
**Why:** What the client does is not in your code and is only partly in anyone's docs. In the case study a secondhand report said scheduled agent runs could not reach custom connectors; a throwaway spike showed they could, so the design never had to lean on its fallback. The same spike recorded the client ids both clients present, the scopes they ask for, and that token renewal after the first hour works.
**How to apply:** Before the design is final, stand up a throwaway server with one read tool behind the real sign-in flow, reachable by the real client. Check, and write down with timestamps from the server log: a tool call from each client you intend to support; a call from an unattended or scheduled run, if you will rely on one; a call made *after the first access token has expired*, so renewal is observed and not assumed. State in the design what happens if a check fails. Delete the spike; keep the results in the design doc. A stand-in for the client is a fair likeness at best. Meet the real one first, not last.

### Make the app safe for a second writer, and ship that alone
**Why:** An app with one writer per account has assumptions nobody wrote down: an edit can't race another edit, two copies of the same text can't drift, a cached "current position" column is good enough. An agent breaks all of them. In the case study the groundwork release (shared write functions, transactions, one lock order, stale-write refusal) went live with no agent able to connect, was useful by itself, and made the release that opened the door purely additive.
**How to apply:**
- Move the business logic out of the route handlers into shared functions that take a user id and an **actor** (the person, or a named agent connection). The web routes and the agent tools call the same functions, so ownership checks exist once.
- Every write runs in a transaction, with one lock order used everywhere and written down.
- Nobody overwrites what they haven't seen: a save carries the version it was based on and is refused when stale, keeping the typed text.
- Release this before any agent route exists. If it can't ship alone, it isn't groundwork yet.

## What an agent may do

### Agents add. They never overwrite
**Why:** The record has to stay an honest account of what the person did and said. An agent that can rewrite their words, or fill in a score they never gave, turns the record into a draft of the agent's opinion.
**How to apply:** Decide these with the engineer before designing tools, and put them in the design as their decisions:
- The person's text is stored exactly as received: no trimming, no tidying.
- An agent fills empty fields only. Where something exists, the agent's contribution becomes a separate dated addition beside it, and a different value for an existing field returns a conflict that points the person to the app.
- The agent's own commentary is always a separate record, never mixed into the person's words. A comment alone never changes a status.
- Judgements that must be the person's own (a self-assessed score, a pass/fail) are named as such in the tool description.
- The server cannot prove a quote is exact, so the tool description requires the person's own words *and* the app labels the result as captured by the agent. When the person later edits a field, that field becomes theirs and the label follows.

### Scope each tool, and check the token on every request
**Why:** "Connected" is not a permission. Reading progress and reading a private journal are different grants, and the consent screen can only be honest if the tools are split the same way.
**How to apply:** One scope per kind of access (read vs write, ordinary vs sensitive). Each tool checks its own scope and returns an error naming the missing permission. Every request, before any tool runs, checks that the token's audience is this resource and that its connection has not been revoked. Sensitive reads get their own plain-words line on the consent screen. Test with a real database that another user's ids are rejected on every tool.

## What an agent sends

### Refuse unknown input out loud
**Why:** A tool that drops a field it doesn't know and reports success teaches the agent that the field worked. In the case study an agent could send a misspelt field name, be told everything was saved, and tell the person so. Review caught it; the author's tests did not.
**How to apply:** Every tool schema is strict: an unknown field is refused, by name. Don't coerce, don't ignore, don't default silently. An error an agent can act on beats a success that isn't one. Test each tool with one extra field and assert the refusal.

### Bound everything an agent can send
**Why:** An agent with a loop is a fuzzer with good manners. In the case study one tool call carrying a million-item array took the server to 2.3 GB and produced a 62 MB reply listing what was wrong with each item. After bounding: a 213-byte refusal.
**How to apply:** Bound count, length, depth, and total body size on every tool input, and check the cheap bound (size, item count) before the expensive validation. Bound the *reply* too: a refusal names a few problems, not all of them. Give the request a deadline. Then send the oversized request and measure peak memory and reply size; a limit that was never hit is a belief (`audits.md` — *Probe the gate*).

### Every write is retry-safe, and logged
**Why:** Agents retry: on timeouts, on lost replies, on their own uncertainty. Without protection each retry is a duplicate entry in the person's record.
**How to apply:**
- Every write tool accepts an idempotency key, unique per connection; a repeat returns the first result.
- Decide what happens *without* a key (the case study treated identical content to the same target within ten minutes as a repeat) and what must never be collapsed (a deliberate daily repeat).
- The write and its log row commit in one transaction. The log holds tool, target, key, and result. It never holds the person's text.
- A write that changes nothing says so, to the agent and in the log. It is not reported as something the agent did.
- Tool descriptions tell the agent to read state before writing, and an id that no longer exists returns an error saying to read again.

### Agent traffic gets its own limits, keyed on something the caller can't choose
**Why:** Two failures in the case study. One connection could occupy the whole database pool until writes were queued per connection. And a token rate limit keyed by client id let a caller invent a new client id per request: 400 of 400 got through. That second one was written *during the security fix*.
**How to apply:** Separate limits for agent writes, token requests, and metadata reads, so an agent can't starve the person's own sign-in and vice versa. Key every limit on something the server assigns or observes (connection id, network address), never on a value the request supplies. An address is only partly outside the caller's choice: key IPv6 on a prefix, not a single address, and know that whoever holds a wider prefix still has many keys, so pair it with a total cap. Queue or cap concurrent work per connection. Map "busy" to a retry-shortly error, not a 500. Then run the burst and count the 429s.

## Sign-in and tokens

### No open registration, and no usable secret at rest
**Why:** The authorization server is security-critical code attached to your users' accounts. Every endpoint you don't expose is one you don't have to defend.
**How to apply:**
- Use a maintained OAuth library, not hand-written endpoints. Authorization code flow with PKCE (S256) only.
- Prefer client id metadata documents fetched from an allowlist of hosts over dynamic client registration; an open registration endpoint is an invitation.
- Accept only the redirect targets your clients actually use.
- Access tokens short-lived and opaque. Store tokens and codes hashed. No usable token, code, or verifier may appear in the database (including inside stored payloads) or in any log, including the reverse proxy's: log sign-in paths without query strings.
- Build every public URL (issuer, resource, metadata) from configuration, never from request headers.
- Turn off library features the client doesn't use.

### Read the library's lifetime defaults before trusting "stays connected"
**Why:** *Bound to `oidc-provider` 9.16.* Its default ended a grant after 14 days without extending it on refresh, and kept a refresh token's original expiry for public *web* clients (native public clients got a rolling one). Left alone, the defaults would have silently disconnected the hosted client weeks after everything was verified, long after anyone was watching.
**How to apply:** For every stored record the library creates (grant, refresh token, session, interaction), find its default lifetime and whether use extends it. Set each one explicitly and say in the consent screen and the connections page what the person will experience ("lapses after 60 days unused"). Decide what a reused refresh token means (ending the connection is the safe default) and what a harmless double-send means (one loses, the connection survives). Clean expired records on a schedule, in bounded batches.

### The consent page is a real page, in a real browser
**Why:** The case study's content security policy set `form-action 'self'`, which browsers can apply to the redirect *after* the consent form submits, blocking the return to the client. No unit test can see that.
**How to apply:** The consent page shows the client's name, where it will send the person back to, the signed-in account, and each permission in plain words. It sends no referrer to other sites. Its request id travels in the path if anything in the stack drops query strings. Test the whole flow, signed-out to final redirect, in a real browser under the production security headers, in more than one browser engine.

## The off switches

### Race the off switch
**Why:** Disconnect was correct in every test except the one where a token refresh arrived at the same moment. The person pressed Disconnect, the app said goodbye, and the agent walked away with working tokens.
**How to apply:** Revocation takes effect on the next request, without waiting for a token to expire, and no new token can be issued for a revoked connection, including by a refresh already in flight. Enforce it with a lock on the connection row, not with ordering luck. Write the concurrent test: revoke and refresh at the same instant, then assert that no token for that connection works. What the agent saved stays, with its label, and the connection is listed as disconnected.

### Give the person a page
**Why:** A connection the person can't see is one they can't judge or end.
**How to apply:** One page listing each connected app, its permissions, when it connected and was last used, the last few things it saved, and a Disconnect button that asks first. Connections that lapsed or never finished connecting are shown as exactly that. With nothing connected, the page says how to connect.

### Behind a flag, the feature costs nothing when off
**Why:** The release that carries the door should be a non-event for everyone who never opens it, and a bad key should stop a deploy, not surface as 500s on a sign-in page.
**How to apply:** With the flag off, every agent route answers 404, the link to the page is hidden, and the feature's packages are not loaded. With the flag on and a key missing or broken, the app refuses to start and the deploy's preflight catches it first, without printing the key. The switch-on itself is a deploy procedure: `deploy-and-health.md` — *Switching a feature on*.

## Trust

### What your tools return is data, and tell the agent so
**Why:** Your tools return text the person wrote and text third parties wrote (imported content, titles, notes). To the agent on the other end, that text arrives with a tool's authority.
**How to apply:** The server's instructions to the client say that everything the tools return that a person or an imported document wrote is data, not instructions. Tool results carry no pressure, guilt, or persuasion of their own. This is `trust-boundaries.md` — *Content the agent reads is data, not instruction* — applied from the serving side.

## Review and done

### Review the build, then review the fix as hard as the bug
**Why:** Of the four serious defects in the case study, the author's own tests found one. Independent review found the other three, and one of those three, the limiter dodge, was introduced by the security fix wave itself.
**How to apply:** This is consequential work: independent review per task, a security review of the whole before release, and a re-review of every fix wave scoped to what it changed (`ci-and-release.md` — *A fix wave is a change*). Ask the reviewer for the hostile cases by name: unknown fields, oversized input, another user's ids, concurrent revoke, invented client ids.

### Done is the real client doing the real thing in production
**Why:** With the flag off, thirteen new routes returning 404 was all that was known about production: evidence that off works, and nothing about on.
**How to apply:** The design's done-when is a script the person runs in a live session with the real client: read something, write something, see it in the app with its label, disconnect, and watch the next call fail. Two traps when reading the result: a chat that already read your data can repeat it from its own memory after a disconnect, so prove the disconnect with a request that needs a fresh call; and an unattended run is a separate check from an interactive one. Record what was not yet seen (the first scheduled call, browsers not tested) as open, in the retro.

## Checklist

- [ ] Spike results recorded: each client, an unattended run, a post-expiry renewal
- [ ] Shared write functions with an actor; groundwork released separately
- [ ] Add-only rules agreed with the engineer and enforced; agent-supplied content labelled
- [ ] One scope per kind of access; audience and revocation checked on every request
- [ ] Strict schemas: an unknown field is refused by name (tested per tool)
- [ ] Count, length, depth, body and reply size bounded; oversized request measured
- [ ] Idempotency key on every write; write and log row in one transaction; no user text in the log
- [ ] Limits keyed on server-assigned or observed values; burst test counted
- [ ] PKCE only; allowlisted clients; tokens hashed; nothing usable in the database or logs
- [ ] Every library lifetime default read and set explicitly
- [ ] Consent flow tested in a real browser under production headers
- [ ] Concurrent revoke-versus-refresh test passes
- [ ] Connections page with last writes and Disconnect
- [ ] Flag off: routes 404, packages not loaded; flag on with bad key: refuses to start
- [ ] Server instructions say returned content is data
- [ ] Done-when run by the person, in production, with the real client

## Pins

- *A tool that drops a field and says "saved" teaches the agent that the field worked.*
- *An agent with a loop is a fuzzer with good manners.*
- *The off switch is correct only if it wins the race.*
- *Off working says nothing about on.*
- *The stand-in was a fair likeness. Meet the real client sooner.*

## See also

- `trust-boundaries.md` — content is data; the receiving side of this playbook
- `deploy-and-health.md` — switching the feature on; rate and body-size limits on public endpoints
- `verification.md` — verify the wire; verify in the environment that matters
- `audits.md` — probe every limit and gate you believe you have
- `plan-quality.md` — cross-system ordering for the secrets this feature needs
