# Verification Before Completion

**Companion skill:** `superpowers:verification-before-completion` enforces the gate: run the command, paste the output, don't claim done without evidence. This playbook adds the *why* (tests ≠ feature), *where* (environment that matters), and *what to verify* (health checks, infrastructure migrations). See `prereqs.md`.

> **Load-bearing.** Paired with `retros.md`. Every other discipline in these playbooks fails the same way when verification is sloppy: confidently, in production.

## Rules

### "Tests pass" is not "feature works." Verify the feature
**Why:** Tests verify the code under test, not the user-visible behavior of the system. A suite can be 100% green while the feature is broken because no test exercised the wire between the parts.
**How to apply:** For UI work, open a browser. For deploy work, hit the live endpoint. For data work, query the data. For API work, read the response *body*, not just the status code. If "done" lives behind a screen, look at the screen. **Infrastructure migrations** specifically need tests on the *interaction* pipeline, not just the *data* pipeline — when you swap a foundation layer (data layer, auth layer, router, state management), the test gap is always on the interaction side because the unit tests were written for the old substrate's assumptions. **Check what each assertion would tolerate** — a green test guarding a weaker property than the invariant (value equality where the invariant is reference identity; `toEqual` where it must be `toBe`) is theater in miniature.

### Would these tests pass if the change were reverted?
**Why:** The sharpest known instrument for separating verification from verification theater. Case study: E2E tests for an nginx routing fix all passed — by hitting the backend and the dev server directly, bypassing nginx, the layer being fixed. Reverted, all green.
**How to apply:** Ask it for every test attached to a change, out loud, at review time. If the answer is yes: rename the test to what it honestly pins, and add a verification in the layer the change actually lives in (often the post-deploy smoke test). Reviewers of delegated work ask it as a standing check.

### When a value crosses a layer boundary, verify the wire, not the fixture
**Why:** Some delivery properties are *structurally invisible* to unit tests — not undertested, unverifiable at that layer. A log-capture fixture reads records before the formatter that discards them; code review can't see the compose file that never forwards the env var. Case study: 40/40 green, and the mandatory manual-integration task found both production-killers in an afternoon — the feature was "entirely correct in code review and entirely broken in production."
**How to apply:** When a value crosses a boundary (middleware→formatter, env→orchestrator→container, service→sidecar), the plan includes a wire-level integration task as a first-class step: run the real stack, capture the actual emitted artifact, compare to the claim. Not extra credit — the only layer that can answer the question.

### Evidence before assertions. Always
This is the core gate in `superpowers:verification-before-completion` — load that skill for enforcement. The playbook-level point: prose summaries of test results ("tests pass") are indistinguishable from hallucinated test results. Paste the command and its output, or it didn't happen. The loudest case — a success claim in a turn where *no command ran at all* — is enforced at the harness layer by the groundskeeper `verification-nudge` Stop hook; if it fires, run the verifying command or restate the claim as unverified.

### Evidence of the *wrong claim* is still theater
**Why:** A green check is only evidence for the specific claim it tests. "180 unit tests passed" is evidence that 180 unit tests passed — not that the feature works, the component renders, the cache-hit path fires, or the touch event reaches the handler. Evidence that answers the wrong question is dangerous precisely because it *looks* authoritative.
**How to apply:** Before accepting any successful output, name the claim the evidence actually supports. If that claim isn't "the feature works," you haven't verified the feature. A unit test proving the data layer is correct is not proof that the cache-hit path fires; run the cache-hit path in a real browser. *Clause:* **the thing verified must be the thing shipped.** A scan and a start-test on the image CI built say nothing about a second image rebuilt on the server from the same commit — different build, different layers, different day's base image. Promote one artifact by digest (`deploy-and-health.md`).

### Verify in the environment that matters
**Why:** Local-passing + CI-failing is the single most expensive failure mode in most projects' histories. Cache backends differ. Databases differ. Node versions differ. Serialization paths differ. "Local green" only proves the code works against the specific lies your laptop tells.
**How to apply:** If the change touches anything that runs in CI or production, run it there before claiming done. If you can't reproduce CI's environment locally, that's the bug — fix the parity gap, then verify. This is the same rule the DevOps playbook pins as "dev == prod." See `deploy-and-health.md`.

### Health checks must check health — and observability must be observed
**Why:** A 200 from `/health` doesn't mean the database is reachable — it means nginx is awake. A health check that can't detect a downed dependency is a status check cosplaying as a health check, and the worst thing it can do is succeed during an outage.
**How to apply:** Health checks must verify actual dependencies (DB ping, Redis ping, downstream reachability) and return them in the response body, with the build SHA, so verifiers can confirm they hit the right endpoint and the right version. **Split status from health** — a lightweight `/health` for load balancers, a full `/api/v1/health` for deploy verification. See `deploy-and-health.md`. **And verify the observability observes:** a case study's error tracker was CSP-blocked into silence for five releases — the security release disarmed the smoke alarm. Fire a deliberate test error through the pipe periodically; nothing downstream of a dead instrument ever complains. **And watch the door, not just the locks:** a watcher on one component (the certificate, the disk) stays green through every failure of the others; the first monitor is an external request for the response a visitor gets (`deploy-and-health.md` — *It comes back on its own*).

### A repair asserts the state it meant to change, not its own exit code
*Source: one case study's incident retro, 2026-06-19. Recorded here 2026-12-20.*
**Why:** A step that succeeds by doing nothing exits 0. A case study shipped a corrected certificate setup script, ran it, got success, and the renewal still failed the same way: the tool judged the live certificate "not yet due", took no action, and left the stored setting it was meant to rewrite untouched (`devops-gotchas.md` #35). The incident ended when a config file was read back, not when a command succeeded.
**How to apply:** After any step meant to change persisted state (a config rewrite, a migration, a flag, a rotated key), read the state back and compare it to what you intended: `grep` the file, query the row, request the endpoint. For idempotent scripts, be able to tell "already correct" from "skipped" in the output. Then run the thing the repair was for (the dry-run renewal, the restart) and watch it succeed.

## The verification checklist (before claiming done)

1. **Name the claim.** "I'm claiming that [specific user-visible behavior] works."
2. **Pick the evidence that actually tests that claim.** Unit tests? Integration tests? A real browser session? A curl against prod?
3. **Run it in the environment the claim is about.** Local for local claims, CI for CI claims, production for production claims. Test with the rudest client you support (native clients don't send the polite headers browsers do); for "we no longer talk to X" claims, the evidence is the network log, not the screenshot.
4. **Paste the command and its output.** Not a summary. The actual output.
5. **Compare the output to the claim.** Does it prove the claim, or something adjacent?
6. **Ask: would this evidence look the same with the change reverted?** If yes, it isn't evidence of the change.
7. **If step 5 or 6 fails, go back to step 2.**

## Pins

- *If you didn't open the thing and use it, you didn't verify it.*
- *The verification command and its output, pasted, or it didn't happen.*
- *If your local doesn't run what CI runs, your local green is a lie.*
- *If your health check can't say what's broken, it can't say anything's healthy.*
- *The right evidence for the wrong claim is still theater.*
- *A test that would pass with the change reverted is not a test of the change.*
- *Unit tests verify the contract at the unit's edge. Delivery happens past the edge — go look at the wire.*
- *An unobserved observer is a prop. Fire a test flare through it now and then.*
- *When the second fix fails the same way as the first, stop fixing and start diagnosing.*
- *An exit code says the command finished. Read the state back to learn what it did.*
- *A green watcher on the wrong door is still an unwatched building.*
- *Scan one artifact, ship another, and the scan verified nothing. What was verified must be what shipped — by digest.*

## See also

- `retros.md` — paired chapter; verification catches the failure, retros convert it into a rule
- `diagnosis.md` — when verification fails repeatedly, build the lab
- `deploy-and-health.md` — health endpoint structure
- `failure-modes.md` — what to do when you notice the verification gap mid-loop
