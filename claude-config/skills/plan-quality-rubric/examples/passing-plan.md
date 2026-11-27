# Golden example — a plan that passes all seven checks

The task: add rate limiting to a public `POST /api/v1/feedback` endpoint (Express + Redis stack). Annotations in *[brackets]* name the rubric check each part satisfies. Pattern-match the shape, not the stack.

---

## Plan: rate-limit the public feedback endpoint

**Spec coverage** *[check 3: every spec section names its task]*
- Spec §1 "limit anonymous submissions" → tasks 3–5
- Spec §2 "return 429 with Retry-After" → task 4
- Spec §3 "limits configurable per environment" → task 2
- Spec §4 "must not affect authenticated admin path" → task 6

**Codebase facts confirmed by exploration** *[check 4: nouns walked against the tree]*
- Endpoint lives in `src/routes/feedback.ts:24`, registered in `src/app.ts:41`
- Redis client already exported from `src/lib/redis.ts` (no new dependency)
- Existing middleware pattern: `src/middleware/auth.ts` — new middleware copies its shape
- `tests/routes/feedback.test.ts` exists and uses `supertest` + `ioredis-mock` — new tests go there, same conventions (NOT a new file)

**Prerequisite from another system** *[check 5: cross-system order-of-operations explicit]*
1. Add `RATE_LIMIT_MAX` and `RATE_LIMIT_WINDOW_S` to the deploy environment (staging first) and confirm with the deploy manifest **before** task 7 ships. Own task, listed first, because the code reads them at boot.

**Steps** *[check 2: each one verifiable outcome with a named check — sized here for a weaker executor, so 2–5 min each]*
2. Add `rateLimit` config block to `src/config.ts` reading the two env vars, defaulting to 10 req / 60 s. *[check 1: actual values, no "sensible defaults TBD"]*
3. Write failing test: 11th unauthenticated POST within the window returns 429.
   **Predicted red:** `expected 429, got 201` — 1 failed, 4 passed in `feedback.test.ts`. *[check 6: named expected output]*
4. Implement `src/middleware/rate-limit.ts`: fixed-window counter keyed `rl:feedback:<ip>`, `INCR` + `EXPIRE`, sets `Retry-After` header on 429.
5. Register the middleware on the feedback route only (`src/routes/feedback.ts`), run the test — predicted: 5 passed.
6. Write failing test: authenticated admin path bypasses the limit (12 POSTs with admin token, all 201).
   **Predicted red:** `expected 201, got 429` — 1 failed, 5 passed.
7. Wire the bypass (skip middleware when `req.user.role === 'admin'`), predicted: 6 passed. Then verify the wire, not the fixture: run the real stack locally (`docker compose up`), hammer the endpoint with `curl` 11 times, paste the 429 + `Retry-After` header from the *actual HTTP response*.

**Descoped, with reasons** *[check 7: restraint written down]*
- Sliding-window algorithm — fixed window is enough at current traffic; revisit if the spec's abuse case materializes.
- Per-user (vs per-IP) limits for logged-in non-admins — spec §1 is about anonymous traffic; filed as ticket.
- Rate-limit headers on 2xx responses (`X-RateLimit-Remaining`) — nice, not asked for.

**Deliberately didn't do** *[check 7, change-scale]*
- Did not touch the adjacent `POST /api/v1/contact` endpoint even though it has the same exposure — separate change, separate test surface. Ticket filed.

---

## Why this passes (and what failing looks like)

- Every step is executable *by someone who isn't the author* — the failing-plan version of task 4 reads "add rate limiting middleware with appropriate configuration," which cannot be executed, only interpreted.
- The predicted reds make drift detectable: if step 3's run says `2 failed`, something about the world differs from the plan — stop, don't push through.
- The exploration section is what makes check 4 honest: this plan *knows* a test file exists. The failing version says "create feedback.test.ts" and collides with reality on step 3.
