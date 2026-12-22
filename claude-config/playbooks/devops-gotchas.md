# DevOps Gotchas

> Thirty-seven traps from the DevOps playbook's Hall of Fame. Severity legend: 🟥 will ship you, 🟧 will burn an afternoon, 🟨 good to know.

**Every entry is a dated belief.** A gotcha is a claim about someone else's software on the day it bit. Tools change; the claim does not update itself; and this file is loaded with the authority of a playbook. So each entry ends with a provenance line:

- **Recorded** — when the entry entered this catalogue (from git history; the incident itself may be older).
- **Bound to** — the tool and version the claim is about, where one was written down. "Version not recorded" means exactly that: the claim may already be stale and nothing here can tell you.
- **Check** — a command that shows whether *your* project is exposed, or that re-tests the claim. "None" means the entry is unverified scar tissue: believe it enough to look, not enough to skip looking.

When a check contradicts an entry, the entry loses. Fix or retire it in the same change (`memory-and-skills.md` — stale is worse than none).

## Most likely to ship you (🟥) — read these first

### 1. `GITHUB_TOKEN`-created releases don't trigger downstream workflows 🟥
This is intentional GitHub security — it prevents workflow loops. But it means release-please running with `GITHUB_TOKEN` creates a real GitHub Release that never fires `release: [published]`, so your `deploy.yml` never runs.
**Fix:** give release-please a token that is not the default one — preferably a short-lived GitHub App installation token minted per run (`actions/create-github-app-token`), otherwise an expiring fine-grained PAT. Releases created with either DO fire downstream workflow triggers. Details and trade-offs in `ci-and-release.md`.
**Workaround until one is set up:** dispatch `deploy-only.yml` manually via `workflow_dispatch` after the Release appears.

*Recorded 2026-04 · Bound to: GitHub Actions platform behaviour (documented, intentional) · Check: `grep -rnE 'token:|GITHUB_TOKEN' .github/workflows/ | grep -i release` — the release step must name a non-default token.*

### 2. `/health` vs `/api/v1/health` 🟥
Have two endpoints. `/health` is lightweight status for nginx/load balancers. `/api/v1/health` is the full authenticated version with `git_sha`. **Your deploy verification must hit the authenticated one** and pass the API key + forwarded headers your middleware requires. Three deploys were once burned chasing a producer that was never broken because the verifier was hitting `/health`.

*Recorded 2026-04 · Bound to: this system's own endpoint convention · Check: `grep -rn '/health' deploy/ .github/workflows/` — every *verification* curl should name `/api/v1/health`.*

### 3. Bash self-reexec after `git pull` 🟥
When your deploy script does `git pull origin main`, any subsequent changes to the script itself are on disk but the running bash is still reading the file it opened at start (the old one, or a splice if it was rewritten in place). Without `exec bash "$0"` after the pull, you are not reliably running the new script.
```bash
if [ -z "${DEPLOY_REEXEC:-}" ]; then
    export DEPLOY_REEXEC=1
    exec bash "$0" "$@"
fi
```

*Recorded 2026-04 · Bound to: bash (any version): scripts are read incrementally from the file · Check: `grep -n -A6 'git pull' deploy/*.sh` — the re-exec guard should follow the pull directly.*

### 4. `docker compose --env-file` didn't propagate to build args 🟥
In one project, compose's `${GIT_REV:-unknown}` substitution for a build-arg value kept resolving to `unknown` across three deploys of env-file fixes. Passing `--build-arg GIT_REV=...` directly on the `docker compose build` command worked. **This entry is an observation, not a diagnosis:** no minimal repro was kept and the compose version was not recorded, so "inconsistent" is the honest limit of what is known. The check below shows what compose actually resolved, which is the first thing to run before believing this entry or doubting it. With build-once-deploy-by-digest (`deploy-and-health.md`) the stamp happens at a single CI build and the question mostly disappears.

*Recorded 2026-04 · Bound to: docker compose, version not recorded — **unverified upstream** · Check: `docker compose -f docker-compose.prod.yml config | grep -n GIT_REV` shows the value compose resolved.*

### 5. Publishable vs. service-role keys on BaaS (Track B) 🟥
- **`anon` / publishable key** — client-safe, goes in the bundle. Protected by RLS on every table. **RLS is your authorization boundary; the key is just an entry token.**
- **`service_role` / secret key** — bypasses RLS. Full admin. Must NEVER appear in client code, CI logs, git, or anywhere a user could see it.
- Never commit the service role key "just for local dev." Local dev uses `supabase start` (or equivalent), which generates local keys that are safe by definition.
- If you need to bypass RLS for one query, use a `SECURITY DEFINER` RPC function, not a leaked key.
- If you see a key in a client bundle and panic: check which one it is. Publishable = fine (RLS protects you). Service role = active incident, rotate immediately.

*Recorded 2026-04 · Bound to: Supabase key model (anon/publishable vs service-role/secret) · Check: `grep -rn 'service_role' src/ dist/ build/ 2>/dev/null` — expect no hits in anything shipped to a browser.*

### 6. Default-to-admin in BaaS handler signatures (Track B) 🟥
A shared handler that takes `client: 'admin' | 'anon'` must default to **anon**, not admin. The unsafe default is the one everyone uses when they don't think about the field. The case study shipped a refactor where the default was `admin` and two public endpoints silently ran with admin keys for a full release. The fix was one line. See `trust-boundaries.md` *The default direction also matters.*

*Recorded 2026-04 · Bound to: design rule; no tool version · Check: grep shared handler signatures for a parameter defaulting to `'admin'` — expect none.*

### 7. PostgREST `.or()` is an injection vector with user input (Track B) 🟥
Passing user input into PostgREST's `.or(...)` string opens an injection path. Entity names with commas, dots, or parentheses break out of the intended filter.
**Fix:** never interpolate user input into `.or()` strings. Use multiple `.eq()` queries in parallel and merge results client-side, or use a database function with explicit parameters.

*Recorded 2026-04 · Bound to: PostgREST filter-string syntax · Check: `grep -rn '\.or(' src/ | grep -E '\$\{|\+'` — any hit interpolates into a filter string.*

### 8. Supabase admin checks must read `app_metadata.role`, not `user_metadata.role` (Track B) 🟥
`user_metadata` is writable by the user themselves via `supabase.auth.updateUser()`. An admin check that reads `user_metadata.role` lets any user grant themselves admin.
```ts
// WRONG — user-writable, trivially escalatable
const isAdmin = session.user.user_metadata?.role === 'admin'
// RIGHT — only the service role can write this field
const isAdmin = session.user.app_metadata?.role === 'admin'
```
Audit every admin check in your codebase the day you add the first one.

*Recorded 2026-04 · Bound to: Supabase Auth metadata model · Check: `grep -rn 'user_metadata' src/ supabase/ | grep -i role` — expect no hits.*

### 26. `certbot --standalone` renewal silently loses the port-80 race against nginx 🟥
A cert originally issued with `--standalone` renews by binding port 80 — which nginx already holds. `certbot renew` then fails quietly on a timer for weeks until the cert expires in production.
**Fix:** reissue with the nginx or webroot authenticator; prove renewal with `sudo certbot renew --dry-run` *while nginx is running*; have a daily job alarm when the *served* cert is within ~20 days of expiry. And verify the fix the same way — a renewal config change you haven't dry-run is a belief, not a fix.

*Recorded 2026-06-19 in the narrative edition, 2026-07-03 in this file · Bound to: certbot with the `standalone` authenticator, nginx holding port 80 · Check: `sudo certbot renew --dry-run` while nginx is running; `grep -H authenticator /etc/letsencrypt/renewal/*.conf` should not say `standalone`.*

### 30. `supabase-js` (and similar SDKs) can require a `WebSocket` global at import time 🟥
Newer client versions construct a realtime client at import; serverless Node runtimes (e.g. Node 20 on Netlify/Lambda) have no `WebSocket` global, so a healthy-looking deploy 502s on first invocation. The bundle compiles clean and lies about it.
**Fix:** polyfill (`import 'ws'`-based shim) or pin the client below the breaking version — and when one project in your fleet hits this, file the memory keyed to the *other* projects' next dependency bump. A clean SPA deploy does not prove the API is alive: curl the endpoint.

*Recorded 2026-07-03 · Bound to: a `supabase-js` release (version not recorded) on Node 20 serverless; Node 22+ ships a `WebSocket` global, so this expires as runtimes move · Check: `node -e 'console.log(typeof WebSocket)'` in the deploy runtime — `undefined` means exposed.*

### 31. `pm2 save` without `pm2 startup` is state with nothing to restore it 🟥
`pm2 save` writes the process list to `~/.pm2/dump.pm2`. At boot, only a unit installed by `pm2 startup` reads it (`pm2 resurrect` by hand reads it too, which is the recovery). Without that unit a host reboot brings back nginx and the database and no app: one case study served 502 to every visitor for 39 days, with a complete, unread dump file sitting on disk. The general rule is in `deploy-and-health.md` — *It comes back on its own*.
**Fix:** `pm2 startup systemd -u <user> --hp <home>` as root, `pm2 save` as the user, then rehearse the boot path (see #33) and confirm the health endpoint answers.

*Recorded 2026-08-15 in the case study's retro, 2026-12-20 in this file · Bound to: PM2 under systemd, PM2 version not recorded · Check: `systemctl is-enabled pm2-<user>` must print `enabled`. Read-only. The kill-and-start rehearsal in #33 is the proof, and it takes the app down: run it at a time you chose, never as an unattended check.*

### 36. A skipped required check counts as passed 🟥
On GitHub, a required status check whose job was skipped by its `if:` reports success, so the pull request can merge. Useful on purpose (a docs-only change skips the test job and still merges), dangerous by accident: a condition that wrongly evaluates false, or a `needs` job that failed and skipped everything after it, waves the change through. The opposite trap sits beside it: a workflow-level `paths` filter means the workflow never starts, and its required checks stay pending forever.
**Fix:** one final gate job with `if: always()` that reads `needs.*.result` and fails unless the right jobs succeeded; make it required. Jobs that must not skip when an upstream job fails use `if: !cancelled() && ...`. See `ci-and-release.md` — *Anything that skips needs one check that cannot*.

*Recorded 2026-12-22, from a case study's retro of the same week · Bound to: GitHub Actions and branch protection required checks, behaviour as documented and as observed in the case study, December 2026 · Check: `grep -nE '^\s+if:' .github/workflows/*.yml` lists every job that can skip; for each one that is a required check, name the job that fails when it skips wrongly.*

## Will burn an afternoon (🟧)

### 9. GitHub default branch vs git-flow 🟧
*Git-flow only. The default recommendation is now trunk-based (`pipeline-foundation.md`), where this cannot happen.*
If you're using `develop` + `main` git-flow, GitHub's default branch must be `develop`. Otherwise release-please and various tools default to the wrong branch. Set this in Settings → Branches **before** wiring up release-please.

*Recorded 2026-04 · Bound to: release-please + GitHub default-branch setting · Check: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`.*

### 10. Docker build context is everything in the build dir 🟧
A default `.dockerignore` doesn't exclude enough. Audit yours regularly. Add a CI step that verifies exclusions (`.git`, `node_modules` not present in the built image). The size shows up in BuildKit's `transferring context` line; the "Sending build context to Docker daemon" message older guides quote is the legacy builder's and no longer appears.

*Recorded 2026-04 · Bound to: Docker with BuildKit · Check: `docker build --progress=plain . 2>&1 | grep 'transferring context'`, plus the CI exclusion step in `ci-and-release.md`.*

### 11. `target-branch` in `release-please-config.json` is silently ignored 🟧
release-please v16+ takes `target-branch` as an **action input** in the workflow YAML, not as a root-level key in the config file. The config file silently accepts it but the value is never used. If release-please opens PRs against the wrong branch, this is almost certainly why.
**Fix:** set `target-branch: main` in the `with:` block of the release-please-action step.

*Recorded 2026-04 · Bound to: release-please v16+ · Check: `jq 'has("target-branch")' release-please-config.json` — expect `false`.*

### 12. release-please needs a Release anchor 🟧
With no prior Release, release-please walks commit history back to the beginning of the repo, often surfacing old `BREAKING CHANGE:` markers and producing wildly wrong version proposals.
**Workarounds:**
- Full 40-char SHA for `bootstrap-sha`
- Manually create an anchor with `gh release create`
- One-shot `release-as: X.Y.Z` in the config, removed immediately after ship

*Recorded 2026-04 · Bound to: release-please (version not recorded) · Check: `gh release list --limit 1` — expect at least one Release.*

### 13. Commitlint `subject-case` rule 🟧
`@commitlint/config-conventional` disallows sentence-case subjects. Start subjects with a lowercase letter. Don't paste issue IDs at the start — put them in parens at the end:
- ❌ `fix(ci): JIRA-153 target main branch`
- ✅ `fix(ci): target main branch (JIRA-153)`

*Recorded 2026-04 · Bound to: `@commitlint/config-conventional` (version not recorded) · Check: `npx commitlint --from HEAD~10` — expect a clean run.*

### 14. Squash-merge divergence 🟧
*Git-flow only.*
Squash-merging into develop, then merging develop → main, then making main-only hotfix commits creates a reconciliation debt on develop. The next `git merge main` into develop will conflict on files both sides touched. Resolve by taking main's version wholesale; this is git-flow's known cost of squash.

*Recorded 2026-04 · Bound to: git-flow with squash merges · Check: `git log --oneline main..develop | wc -l` and the reverse — both growing means the debt is accruing.*

### 15. "Evil merges" 🟧
*Bites hardest under git-flow, where long-lived branches are merged into each other routinely. Any merge between long-diverged branches can do it.*
Git's 3-way merge can produce surprising results where a line removed on one side silently reappears on the other after merge, because the base commit didn't have the line. **Always review merge results line-by-line before committing.** One case-study project nearly shipped a `release-as: X.Y.Z` line that had been removed on `main` but reappeared after a `main`-to-`develop` merge.

*Recorded 2026-04 · Bound to: git three-way merge (any version) · Check: none mechanical — read every merge commit's diff against its first parent: `git show --first-parent <merge>`.*

### 16. `export VAR=$(...)` and `local VAR=$(...)` hide failures from `set -e` 🟧
When a command substitution is the argument of `export`, `local`, `declare`, or `readonly`, the statement's exit status is the builtin's — which succeeded — so `set -e` does not abort even though the substituted command failed. A *plain* assignment is different: `FOO=$(failing-command)` takes the substitution's status and does abort. (An earlier version of this entry said plain assignment also masks the failure. It does not; the check below is the probe that corrected it.)
**Fix:** declare and assign separately — `FOO=$(cmd); export FOO` — or check explicitly: `FOO=$(cmd) || exit 1`. `shellcheck` flags the masking form as SC2155.

*Recorded 2026-04 · Bound to: bash (re-tested 2026-11-26 on bash 3.2.57) · Check: `bash -c 'set -e; export F=$(false); echo masked'` prints `masked`; `bash -c 'set -e; F=$(false); echo masked'` prints nothing. `shellcheck` reports SC2155.*

### 17. Vite + `import.meta.env.npm_package_version` is unreliable (Track B) 🟧
The value depends on which npm version invoked the build and on the surrounding Vite configuration. A case-study project shipped a release where the live footer displayed `v1.0.0` long after they were on v5.0.
**Fix:** read `package.json` directly with `readFileSync` at config-evaluation time, inject via Vite's `define:`. Deterministic. Always works.

*Recorded 2026-04 · Bound to: Vite + npm, versions not recorded · Check: `grep -rn 'npm_package_version' .` — expect no hits outside `node_modules`.*

### 18. The Guard That Came Before the Secret (both tracks, bites Track B more) 🟧
A deploy that adds a startup check for a new env var / secret / config / database row must include the step that creates the prerequisite, executed **before** the deploy lands. A case study shipped a startup check for `IP_SALT` that wasn't in the production secrets vault; the container exited, auto-rollback caught it after two retries. Fix was thirty seconds, outage was thirty minutes. See `plan-quality.md` *cross-system ordering.*

*Recorded 2026-04 · Bound to: no tool version; a sequencing rule · Check: none mechanical — the cross-system ordering walk in `plan-quality.md`, done before the deploy.*

### 19. Netlify Edge Function sandbox restrictions (Track B) 🟧
Netlify Edge Functions run in a Deno sandbox stricter than `deno run` locally. **`Deno.readFile()` is blocked.** Code that loads fonts, static assets, or JSON config from the function's own filesystem will fail in production with no clear error — the function crashes silently or returns an opaque 500.
**Fix:** fetch fonts and static assets from a CDN URL at runtime instead of bundling them with the function. This was observed on Netlify only. Other edge runtimes have their own filesystem limits, which are not this one and were never tested here — an earlier version of this entry extended the claim to Cloudflare Workers and Vercel Edge Functions without evidence. Probe the runtime you deploy to.

*Recorded 2026-04 · Bound to: Netlify Edge Functions (Deno), version not recorded — observed on Netlify only · Check: deploy a function that reads one bundled file and `curl` it; do not infer from `deno run` locally.*

### 27. Docker compose derives its project name from the directory — worktrees collide 🟧
Two checkouts of the same repo (e.g. a git worktree next to the main clone) run `docker compose up` and fight over the same host ports, or silently create a second parallel stack, because compose namespaces by directory name. One case-study session lost 45 minutes to this.
**Fix:** pass an explicit `--project-name <project>` and point the worktree at the main checkout's env with `--env-file` — or rebuild just the service under test into the main stack instead of running a second one.

*Recorded 2026-07-03 · Bound to: docker compose project naming · Check: `docker compose ls` — two projects from one repo, or one project where you expected two, is this trap.*

### 28. A `public/_redirects` file outranks `netlify.toml` redirects 🟧
Netlify's file-based redirects take precedence over the TOML config. A bare catch-all in `_redirects` will eat your `/api/v1/*` proxy rules — the API 404s or serves SPA HTML while the config looks correct. The trap fires hardest on the *third* near-identical project, when muscle memory says the pattern is proven and nobody diffs the routing layer.
**Fix:** when a "known-good pattern" misbehaves in a new repo, diff every routing input — including files the pattern never mentions.

*Recorded 2026-07-03 · Bound to: Netlify redirect precedence · Check: `ls public/_redirects static/_redirects 2>/dev/null` — if one exists, it wins over `netlify.toml`.*

### 29. Platform CLIs can return truncated secret values and exit zero 🟧
One case study watched `netlify env:get` return a 20-character slice of a 64-character secret; the downstream function correctly rejected it, and the *code* took the blame for an hour.
**Fix:** when a sourced secret is rejected, verify its **length** (and prefix) before doubting the consumer — `echo -n "$SECRET" | wc -c`, never `echo "$SECRET"`. Secrets never get printed to the transcript; see `trust-boundaries.md`.

*Recorded 2026-07-03 · Bound to: Netlify CLI `env:get`, version not recorded · Check: `printf %s "$SECRET" | wc -c` against the length the secret should have.*

### 33. PM2's systemd unit fails to start while a hand-started PM2 daemon is running 🟧
After an outage you start the process manager by hand, then install its boot unit and try `systemctl start`. It fails with "the service did not take the steps required by its unit configuration": the unit is `Type=forking`, systemd expects to launch the daemon and adopt its PID, and one is already there.
**Fix:** stop the hand-started daemon as its own user (`pm2 kill`), then `systemctl start` the unit and let systemd own it from then on. The few seconds of downtime double as the rehearsal of the boot path.

*Recorded 2026-08-15 in the case study's retro, 2026-12-20 in this file · Bound to: `pm2-<user>.service` generated by `pm2 startup systemd`, versions not recorded · Check: `systemctl is-active pm2-<user>` prints `active`.*

### 34. Next.js standalone builds copy `.env` at build time; a reload keeps the old values 🟧
With `output: "standalone"`, `next build` copies the `.env` and `.env.production` it loaded into `.next/standalone/`, and the standalone server reads those copies. Where the process manager does not inject the variables itself, editing the shared env file and reloading changes nothing. Changing a flag or a key needs a rebuild, and rolling back to an older release brings back the flag and keys that release was built with.
**Fix:** treat an env change as a full deploy. Say so in the runbook, and say what a rollback does to settings (`deploy-and-health.md` — *Prove how a setting reaches the running process*).

*Recorded 2026-12-17 in the case study's operator guide, 2026-12-20 in this file · Bound to: Next.js 16.5.2, `output: "standalone"`, run from `.next/standalone/server.js` by a process manager that sets only `NODE_ENV`, `PORT` and `HOSTNAME`. Derived by reading Next's build code (`writeStandaloneDirectory`); a reload keeping a stale value was not observed directly · Check: `diff <shared env file> <release>/.next/standalone/.env` (and `.env.production`) — a difference is a setting the build did not carry. It shows file drift, not what the process read.*

### 35. `certbot --keep-until-expiring` exits 0 without rewriting the stored authenticator 🟧
Certbot stores the authenticator per certificate in `/etc/letsencrypt/renewal/<name>.conf` and rewrites it only when it actually obtains a certificate. A setup script that switches authenticator but passes `--keep-until-expiring` against a still-valid certificate reports "not yet due for renewal", exits 0, and leaves the old authenticator in place. The fix for #26 was merged, deployed, green, and had changed nothing.
**Fix:** read the stored authenticator first; when it is not the one you want, force one real reissue (`--force-renewal`) through the new authenticator, then read the file back and run the dry-run renewal. The general rule is `verification.md` — *A repair asserts the state it meant to change*.

*Recorded 2026-06-19 in the case study's retro, 2026-12-20 in this file · Bound to: certbot renewal config, version not recorded · Check: `grep -H authenticator /etc/letsencrypt/renewal/*.conf` shows the intended authenticator, and `sudo certbot renew --dry-run` passes with the web server running.*

### 37. The `job` context does not exist in job-level `env` 🟧
A service container published on a random host port is read with `${{ job.services.<name>.ports['<port>'] }}`. Put that in the job's `env:` block and GitHub rejects the whole workflow file, so no check runs at all. The `job` context is only available to steps.
**Fix:** the first step writes the value to `$GITHUB_ENV` (`echo "DATABASE_URL=...${{ job.services.postgres.ports['5432'] }}/db" >> "$GITHUB_ENV"`). Pin the line with a test that reads the workflow; `actionlint` also reports the misuse.

*Recorded 2026-12-22, from a case study's plan and retro of the same week · Bound to: GitHub Actions context availability, December 2026, runner 2.339.1 · Check: `actionlint` on the workflow; or `grep -n 'job\.services' .github/workflows/*.yml` and confirm each hit is inside a step.*

## Good to know (🟨)

### 20. Slack `mrkdwn` is not standard Markdown 🟨
`##` headers, `-` bullets, blockquotes — all render as literal text in Slack. Use Block Kit JSON with `header`/`section`/`context`/`fields` blocks and `*bold*` for emphasis. Links are `<url|text>`, not `[text](url)`.

*Recorded 2026-04 · Bound to: Slack message formatting · Check: post the payload to a test channel and look at it.*

### 21. `sed` delimiter injection on user input 🟨
Any workflow that takes a `workflow_dispatch` input and passes it into a `sed` substitution is vulnerable — a user typing the delimiter character breaks the sub. Pipe is the classic: `inputs.reason="foo | bar"` breaks `sed "s|REPLACE|${{ inputs.reason }}|"`. Use `jq -n --arg` for any JSON construction involving user input.

*Recorded 2026-04 · Bound to: GitHub Actions expression interpolation into shell · Check: `grep -rnE 'sed .*\$\{\{ *(inputs|github\.event)' .github/workflows/` — expect no hits.*

### 22. Hyphens in wordlists become phrase separators 🟨
If your code does `"-".join(random.choices(words, k=3))` and the wordlist contains hyphenated words like `"drop-down"`, your "three-word phrase" splits into 4 parts instead of 3. Audit any wordlist used for string composition where the join character also appears inside items.

*Recorded 2026-04 · Bound to: design rule; no tool version · Check: `grep -c -- '-' <wordlist>` — a non-zero count with a `-` join character is the bug.*

### 23. Supabase edge function deployment latency (Track B) 🟨
`supabase functions deploy` reports success when the code is *uploaded*, not live. A post-deploy verification hitting the function immediately can hit the old version.
**Fix:** include a marker in the new build (version constant, SHA in a header, build timestamp in a JSON response); have the verification wait until the response includes the new marker before declaring the deploy verified.

*Recorded 2026-04 · Bound to: Supabase CLI `functions deploy`, version not recorded · Check: `curl` the function and compare its build marker to the one just deployed, in a loop with a timeout.*

### 24. `deno.lock` v5 vs Supabase CLI version mismatch (Track B) 🟨
Toolchain version drift between local and CI is the quiet killer. A newer local toolchain produces lockfiles an older CI tool can't parse. Pin the toolchain version explicitly in CI (`actions/setup-node`, `actions/setup-python`, `denoland/setup-deno` with fixed versions); pin it locally too (`.nvmrc`, `.python-version`, `rust-toolchain.toml`); make CI fail loudly if local doesn't match.

*Recorded 2026-04 · Bound to: `deno.lock` v5 vs a Supabase CLI release that predated it; exact versions not recorded · Check: compare `deno --version` locally with the version pinned in CI.*

### 25. Vitest version sensitivity to Node version (Track B, applies anywhere) 🟨
Your test runner has version sensitivities. One case-study project saw 159 tests go from 7 seconds to 7 minutes after a Node bump, because Vitest 1.6.1 had a 57× slowdown on Node 25. **When CI starts feeling slow, audit toolchain versions *before* refactoring tests.** The runner-vs-runtime compatibility matrix is the first place to look.

*Recorded 2026-04 · Bound to: Vitest 1.6.1 on Node 25 — bound to exactly those versions · Check: `npx vitest --version && node --version`; if neither matches, this entry is history, not a warning.*

### 32. `pm2 list` as the wrong user shows an empty table that is not your app 🟨
PM2 keeps one daemon per user. Run as root, `pm2 list` spawns a fresh root daemon under `/root/.pm2` and prints an empty table, which reads as "the app is gone" when it may be running fine under the app's user (and leaves a stray daemon behind). The line "Spawning PM2 daemon" in the output means there was no daemon *for this user* until now.
**Fix:** run PM2 commands as the app's user, and kill any stray daemon you spawned. To learn whether the app is up, ask the socket.

*Recorded 2026-08-15 in the case study's retro, 2026-12-20 in this file · Bound to: PM2's per-user daemon, version not recorded · Check: `ss -tlnp | grep <port>` shows who is listening; `ls /root/.pm2 2>/dev/null` shows whether a stray root daemon was ever spawned.*

## How to use this file

- **Before touching the relevant phase**, read the 🟥 entries for that phase.
- **When a deploy behaves weirdly**, grep this file for the symptom before assuming you have a new bug.
- **After a surprise ships**, add a new entry here and renumber nothing — numbers are stable across the playbook. Write the provenance line at the same time, while you still know the versions: tool, version, date, and the command that shows exposure. An entry without them is a rumor with a severity badge.
- **At audit time** (`audits.md`), run the checks for the entries that apply to the project, and retire any entry whose tool has moved past the version it is bound to.

## See also

- `pipeline-foundation.md` — the gotchas around branching, .dockerignore, VERSION
- `ci-and-release.md` — the gotchas around release-please + tokens
- `deploy-and-health.md` — the gotchas around the deploy script and health endpoints
- `trust-boundaries.md` — the "default direction" rule behind #6
