# Golden example — a verification done right (after being done wrong)

The claim under test: *"the deploy manifest now includes the git SHA, and the health endpoint reports it."* Two attempts shown; the first is the theater the checklist exists to catch.

---

## Attempt 1 — rejected

> Done — added `git_sha` to the manifest writer and the health response. All tests pass:
>
> ```
> Test Suites: 14 passed, 14 total
> Tests:       212 passed, 212 total
> ```

**Checklist applied:**

1. *Name the claim.* "The deployed system reports its git SHA at `/api/v1/health`."
2. *Name what the evidence supports.* 212 unit tests passing supports "212 unit tests pass" — the health test asserts against a **mocked** manifest fixture (`tests/health.test.ts` builds `{git_sha: 'abc123'}` by hand). It never proves the deploy writes the real value.
3. *The revert question.* Would these tests pass with the change reverted? The manifest-writer test: no — good, it pins the writer. The health test: **yes**, the mock supplies the field either way. The health test is pinning the fixture, not the wire.
4. **Verdict: evidence of the wrong claim. Rejected.** The gap is layer-boundary shaped: value crosses deploy-script → manifest file → health handler, and no test rode the wire.

## Attempt 2 — accepted

Deploy to staging, then interrogate the running system — the environment the claim is about, with the rudest client available:

```
$ ./deploy.sh staging
...
deploy: wrote manifest {"version":"3.4.1","git_sha":"9f31c2a","deployed_at":"2026-07-03T21:14:09Z"}
deploy: health check passed (200 in 84ms)

$ curl -s https://staging.example.app/api/v1/health -H "Authorization: Bearer $STAGING_TOKEN" | jq .
{
  "status": "ok",
  "version": "3.4.1",
  "git_sha": "9f31c2a",
  "dependencies": { "postgres": "ok", "redis": "ok" }
}

$ git rev-parse --short HEAD
9f31c2a
```

**Checklist applied:**

1. Claim: staging reports its git SHA. ✔ named.
2. Evidence: the actual HTTP response **body** from the deployed environment — not a status code, not a fixture. ✔ right evidence for the claim.
3. Environment: staging, the environment the claim is about. ✔
4. Output pasted, not summarized. ✔
5. Output vs claim: `git_sha: 9f31c2a` in the response **equals** `git rev-parse --short HEAD` — the cross-check that closes the loop. A SHA in the response that matched *nothing* would be theater with extra steps. ✔
6. Revert question: with the change reverted, the response has no `git_sha` field — this evidence could not exist. ✔

**Verdict: claim verified.** One sentence of residue for the retro: *the unit suite was green through the entire gap; the wire test was the only witness.*

---

## The transferable shape

Wrong evidence is usually *green*. The tell is never the color — it's whether the evidence would survive the revert question, and whether it comes from the environment the claim is actually about. When a value crosses a layer boundary, one `curl` against the real stack outranks two hundred unit tests.
