# CI and Release Automation

> What runs on every push, every PR, and every release. CI catches the bugs your laptop doesn't; the release system turns green main into a live URL without anyone remembering a command.

## CI rules

### Workflow lint is the first job
**Why:** Workflows that don't parse, shell snippets with injection bugs, unpinned actions, invalid YAML — these are bugs in your CI/CD *code*. If the first job doesn't catch them, you find out by way of a deploy that failed in a confusing way on a Friday.
**How to apply:** `actionlint` as the first job in every CI workflow. Pin the action. Fail the pipeline on any finding. `shellcheck`-style rules fire on shell steps too — fix every `SC` finding, don't suppress them. `actionlint` checks that a workflow is *well-formed*; it does not check that it is *safe*. Add a workflow security linter (`zizmor` is the reference) beside it for the class it cannot see: template injection from `${{ github.event.* }}` into `run:` blocks, `pull_request_target` checking out untrusted code, over-broad token permissions, unpinned actions.

### Every workflow declares the least privilege it needs
**Why:** A workflow token is a credential that runs whatever the workflow runs, including a compromised action or an agent that just read an attacker's issue text. The default token scope is whatever the repository setting says, which is usually more than any one job needs.
**How to apply:** A top-level `permissions: {}` (or `contents: read`) in every workflow, with each job adding only what it uses. Cloud credentials come from OIDC federation (`id-token: write` plus a role the provider trusts for this repo and branch), not from long-lived keys stored as secrets — a key that does not exist cannot leak. No secrets on triggers that run untrusted code (`pull_request` from forks; anything reached through `pull_request_target`). *Clause — agents in workflows:* a coding agent invoked from CI is a job that executes instructions found in issue and PR text. Give it a read-only token unless its task is to push, never the release or deploy credentials, and never the ability to approve (`trust-boundaries.md`).

### SHA-pin every third-party action
**Why:** `@v4` or `@main` is a supply-chain vulnerability — the author can push a new commit under that tag and your CI will run it silently. SHA pins can't be rewritten.
**How to apply:** Every `uses:` line points to a 40-char SHA with a comment recording the human version: `uses: actions/checkout@abc1234... # v4.1.1`. Use `dependabot` or `renovate` to bump the SHAs with PRs you can review.

### Dependencies wait before they land, and new ones get checked
**Why:** The fastest-moving supply-chain attacks publish a malicious version and are caught within days. An update bot that merges the newest release the hour it appears is a subscription to that window. Agents add a second route: a model can name a package that does not exist, or that exists only because someone registered the name models tend to invent.
**How to apply:** Configure a minimum release age on the update bot (dependabot `cooldown`, renovate `minimumReleaseAge`) — a few days for patch and minor, longer for majors. Install from the lockfile in CI (`npm ci`, `pip install --require-hashes`, `uv sync --frozen`), never a floating resolve. When an agent adds a dependency, the PR shows the registry page was checked: the package exists, it is the one intended, it has a history. A new dependency is a Large-row action, not a file edit.

### Tests run against real dependencies, not mocks
**Why:** Integration tests with mocked databases pass locally and fail in prod when the migration behavior diverges. The case study's "Cache That Lied In CI" burned a release on exactly this gap — local used an in-memory cache that skipped serialization; CI used real Redis. See `verification.md` *Verify in the environment that matters.*
**How to apply:** CI spins up real Postgres, real Redis, real whatever-you-use. Tests run against those services, not mocks. If a gap exists (local runs SQLite, CI runs Postgres), that gap is the bug — fix the parity, then run the test.

### Secrets scanning runs on every push
**Why:** Leaked secrets in git history are forever. A scan on every push catches them at the wall closest to the author; a scan on a schedule catches them after someone's already cloned the repo.
**How to apply:** `trufflehog` or equivalent on every push *and* against the full git history. Fail on CRITICAL findings. Rotate any key that gets flagged immediately, before asking "was it really exposed?"

### Vulnerability scans on dependencies and images
**Why:** Your dependency tree has known CVEs you don't know about. An image scanner catches the ones that made it into the final layer. Finding them in CI is free; finding them in the security audit mailbox is not.
**How to apply:** `pip-audit` / `npm audit` / equivalent on dependency installs, failing on CRITICAL. `trivy` on the built Docker image, failing on CRITICAL+HIGH. Pin `--ignore-unfixed` off — an unfixed CVE is still a CVE.

### Docker build validation
**Why:** A build that succeeds doesn't mean the image does what you think. The case study's "Docker Port Mappings That Weren't" shipped four releases before anyone noticed the container was unreachable — CI had validated the image *built*, not that it *answered*.
**How to apply:** After the build, verify: (1) the image doesn't contain things it shouldn't (`.git`, `node_modules`, `__pycache__`) — fail if they're present; (2) the image actually starts and responds to a basic healthcheck before CI passes.

### Build once. Push by digest. Deploy that digest
**Why:** Every check above is a claim about one specific image. If the deploy then rebuilds from source on the server, production runs an image no scan, no start-test, and no test suite ever saw — same commit, different build, different base-image pull. "Check that what was verified is the thing that shipped" (`verification.md`) is not satisfiable any other way.
**How to apply:** Decide which build ships, and make it the only one that can. The arrangement that closes, with nothing left to reconcile by hand:

1. The **release workflow** — triggered by `release: published`, so it runs *after* the Release PR has bumped `VERSION` — checks out the release tag and builds the production image once, stamping `GIT_REV` with `--build-arg`.
2. It pushes the image and takes the digest (`sha256:…`) from the push as a job output.
3. The scan and start-test jobs `need` the build job and run against `image@sha256:…` — the pushed artifact, not a local tag.
4. The deploy job `needs` those jobs and is handed the same output. It pulls `image@sha256:…`: never a tag, never a rebuild.
5. The deploy manifest and the full health endpoint report the digest.

Because build, scan, and deploy are jobs of one workflow run, "the release carries the digest" is a job output, not a convention, and the deploy cannot start until the checks on that exact image have passed. Pull-request and `main` CI still build and test an image, to catch breakage early; that image is never deployed and never pushed to the repository deploys pull from. Optional and cheap once the digest exists: a build-provenance attestation for it.

### Bundle size, performance, and accessibility budgets (frontend)
**Why:** Bundle sizes grow silently. Lighthouse scores degrade silently. Accessibility violations slip past visual review. Each is a gate you either install or get bitten by later.
**How to apply:** A bundle-size assertion on every frontend build, failing if the main bundle exceeds a budget. Lighthouse CI with explicit score thresholds (performance, accessibility, best-practices, SEO). `axe-core` accessibility tests in the E2E suite, failing on violations. `@testing-library/user-event` for interaction tests, Playwright for cross-device E2E, at least one touch-device profile.

### Rehearse CI with CI's own names
*Source: one case study's retro, December 2026. Recorded here 2026-12-20, with the rule below it.*
**Why:** A case study ran every CI step on a clean copy before asking for the merge. All green; the merge was approved; CI failed. A late fix had tightened a guard test to require a database name ending in `_test`. The rehearsal used such a database; CI's schema-drift job used one with a different name. The rehearsal passed because the rehearsal wasn't the play. (The same rehearsal did catch a coverage floor miss. One for two.)
**How to apply:** A pre-merge rehearsal reads its commands, job by job, from the workflow file: same environment variables, same service names, same database names, same Node or Python version. Anything the rehearsal chose for itself is an assumption under test, not the pipeline. Better still, run the workflow itself on the branch (a pull request, `workflow_dispatch`, or a local runner). This is `verification.md` — *Verify in the environment that matters* — with the reminder that names are part of the environment.

### A fix wave is a change. Review it as hard as the bug
**Why:** In the same case study, the security fix for a rate-limit gap added a limiter keyed on a value the caller supplies, which a caller could vary per request: 400 of 400 requests passed. The regression was written by the fix. Later a small fix to a test, made while `main` was red, was merged with no reviewer at all and became the only line on `main` that cycle nobody but its author had read.
**How to apply:** Every fix round gets a re-review scoped to what it changed, with the question "what did this fix make possible?" asked of each change. Cap the rounds, and when a round introduces a new defect, say so in the record. A fix merged without review, however small, is named in the retro as exactly that.

## Where the jobs run, and when they run at all

*Source: one case study's retro, 2026-12-22 (a private repository, one contributor, a Node app deployed over SSH). Recorded here the same day. The case study had not yet read its bill, rebooted the machine, or seen a runner update itself; those are in its retro as unverified, and they are unverified here.*

Hosted CI is metered. When the meter is the constraint, there are two questions, in this order: does this change need the pipeline, and does the pipeline need someone else's computers? Neither is a reason to check less.

### Skip what a change cannot affect, and err in one direction
**Why:** A one-line fix to a retrospective bought the case study a full lint, test, build, drift check and a production deploy of code that had not changed.
**How to apply:** A first job classifies the change before any install step. If every changed file is documentation, the heavy jobs and the deploy are skipped and a small docs job runs instead. The details that carried the weight:
- **Skip with a job-level `if:`, never a workflow-level `paths` filter.** A workflow that never starts leaves its required checks pending forever.
- **Any error or doubt means "code".** Downstream jobs run unless the output is the exact string `false`; a failed classifier runs everything.
- **Some docs are not docs.** Files under `docs/` that code or tests read go on an explicit exception list, with a guard test that searches the source for such paths.
- **A push is measured from the last successful deploy,** not from the previous commit, so code that never deployed cannot hide behind a later docs-only push.
- **A change cannot be judged by its own classifier.** A pull request's run uses the pull request's scripts. The workflow step treats any change under `.github/` or the CI scripts as code before it calls the classifier. (This closes the classifier route. A pull request that rewrites the workflow itself still runs its own version; that is what review and branch rules are for.)

### Anything that skips needs one check that cannot
**Why:** On GitHub a required check whose job was skipped counts as passed (`devops-gotchas.md` #36). That is what lets a docs-only pull request merge, and it is also how a wrongly skipped job waves a change through.
**How to apply:** A final gate job with `if: always()` that `needs` the classifier and every job a change of that kind must pass. It succeeds only when the change was classified and the right jobs for that class report `success` (and, for docs-only, the code jobs report `skipped`). Make it a required check. Jobs that must run when the classifier itself fails use `if: !cancelled() && ...`. Keep the gate's script between markers and run it from a unit test.

### Checks may run on your own machines. The deploy stays on a clean, central runner
**Why:** The case study first moved all eight jobs to runners on a desktop. The final review pointed out what that meant: the production SSH key on a machine that runs every pull request's code with the Docker socket mounted, and a deploy over a session from a machine that may go to sleep. The engineer's answer removed a page of accepted risk: keep the deploy where it is configured, move only testing and validation. The split costs a few hosted minutes per deploy.
**How to apply:**
- **Runners are containers,** started and stopped by one script in the repo (`up [count]`, `down`, `status`; `status` exits non-zero when none is online). Official runner image, pinned by version, plus whatever the workflow calls that the image lacks (the case study's first plan missed `gh`, which would have silently turned the docs-only skip off). Named after the host so a second machine does not clash. Registration and removal tokens go in through the environment, never as arguments, and are never printed.
- **A dedicated label, and no fallback to hosted runners.** With no runner online a run waits; it does not pass and it does not quietly spend hosted minutes.
- **The deploy job, and only it, runs on a hosted runner and reads the deploy credential.** Pin this with a test that reads the workflow: it fails if the deploy moves, or if the credential or a hosted runner appears in any other job.
- **The runner shares the machine's Docker with your dev stack.** Service containers take a random host port, and the job reaches them at `host.docker.internal`, not `localhost` (`devops-gotchas.md` #37 for where the port can be read). Two runs at once must not collide: try it.
- **The mounted Docker socket is a written, dated, accepted risk.** Any code a job runs can control the machine's Docker. That is tolerable only where a compromised dependency is the whole threat: private repository, fork pull requests off, known contributors. On a public repository, or one that runs fork pull requests, do not do this.
- **Size it.** The case study measured about 1.2 GB per runner at peak and allows 4 GB each; the script warns when Docker has less.
- **Write down the way back** to hosted runners, and say whether it has been tried.

### Prove the two properties that matter more than speed
**Why:** Moving the checks changes who enforces them. "The checks still block" is a belief about branch rules and runners until a run shows it (`verification.md`, `audits.md` — *probe the gate*).
**How to apply:** Before the move is called done, on throwaway pull requests: (1) a deliberately failing change is blocked from merging; (2) with every runner removed, a new run sits queued and the pull request stays blocked until a runner returns. No runner means "wait", never "pass". Then one docs-only change end to end, checking that production did not move.

## The CI job graph (what runs when)

```
PR / push to main (validation only — nothing here is deployed):
push → workflow-lint → commitlint → backend-tests → docker-build → image-scan
     (+ workflow          ↘ secrets-scan
      security lint)      ↘ frontend-tests → bundle-size → lighthouse → a11y-tests → e2e-tests

release published (the build that ships):
tag → build once → push → [digest] → image-scan@digest → start-test@digest → deploy@digest
```

All jobs run in parallel where dependencies allow. **`workflow-lint` must be first and must block everything.** A broken workflow can't be trusted to run the other jobs correctly.

Watching a pull request's checks and fixing what goes red is now a harness built-in (Claude Code's `/steward`). This playbook is about which gates exist and what each one proves; let the built-in do the watching.

## CI notifications

- **CI failures on `main` notify the team channel** (Slack, Discord, equivalent). Use Block Kit JSON with explicit fields, not raw markdown. Slack's `mrkdwn` is not standard Markdown — see `devops-gotchas.md`.
- Use `jq -n --arg` to build notification payloads involving any dynamic content. **Never** use `sed` substitution on user input — it's an injection vector. See `devops-gotchas.md`.

## Release automation (release-please)

### Setup
- **Pick a release tool** that reads conventional commits and opens Release PRs automatically: `release-please-action` is the reference.
- **Config file (`release-please-config.json`)** lives at repo root. It controls changelog generation and version-bumping rules.
- **`target-branch` is an action input, not a config-file key.** Passing it in the config file is silently ignored. Set it in the `with:` block of the release-please-action step in the workflow YAML.
- **Create a Release anchor.** With no prior Release, release-please walks commit history back to the beginning of the repo and can surface ancient `BREAKING CHANGE:` markers, producing wildly wrong version proposals. Options: full 40-char SHA for `bootstrap-sha`, or create an anchor Release manually with `gh release create`, or use a one-shot `release-as: X.Y.Z`.

### The critical token gotcha
- **Releases created with the default `GITHUB_TOKEN` do NOT trigger downstream workflows.** This is intentional GitHub security to prevent workflow loops. Result: release-please creates a real GitHub Release, and your `deploy.yml` wired to `release: [published]` never fires.
- **Fix:** give release-please a token that is not the default one. Prefer a **GitHub App installation token**: create an App with `contents: write` and `pull-requests: write` on this repository only, store its id and private key as secrets, and mint a token per run with `actions/create-github-app-token`, passing it as `token:`. It expires within the hour, it is scoped to one repo, and it is not tied to a person who may leave.
- **The older fix** — a fine-grained Personal Access Token with `contents: write`, stored as `RELEASE_PAT` — works and is what earlier editions recommended. Its costs are that it is long-lived, it acts as you, and it stops working when you do. If you use one, give it an expiry and a calendar entry.
- **Workaround while neither is set up:** manually dispatch `deploy-only.yml` via `workflow_dispatch` after the Release appears.

### The self-approval setting
- The repository setting **"Allow GitHub Actions to create and approve pull requests"** governs the default `GITHUB_TOKEN` only. It is one switch for two powers: with it on, any workflow — including an agent running in one — can open a pull request *and approve one*, and if `main` requires only "one approving review," a workflow can then satisfy its own gate.
- **With the App token recommended above, leave it off.** Release-please opens its Release PR as the App, so the setting is not needed, and off is the safe default. Earlier editions told you to enable it; that advice belonged to running release-please on `GITHUB_TOKEN`.
- **If something does need it on**, close the approve half at the branch rule: require review from a code owner (or a named human team), and dismiss stale approvals on new commits.
- Either way, probe it rather than believe this paragraph — it describes GitHub's behaviour from documentation, not from a test run in this repo: open a throwaway PR from a workflow and confirm it cannot be merged on a workflow's approval alone.

### The release flow end-to-end
```
feature branch → PR → main (checks + non-author review)
                → release-please opens Release PR (bumps VERSION, regens CHANGELOG)
                → human merges Release PR → GitHub Release published (by the App token)
                → release workflow: build once from the tag → push → scan and start-test that digest
                → deploy job pulls that digest → smoke tests pass → nginx flip → notifications
```

### Emergency dispatch
- `deploy-only.yml` exists as a `workflow_dispatch` workflow for the case when the release event didn't fire and you need to deploy the current `main` immediately. One-button recovery path.

## Phase 2–3 + Phase 5 verification

- [ ] `workflow-lint` is the first job and passes; a workflow security linter runs beside it
- [ ] Every workflow has an explicit `permissions:` block; cloud credentials come from OIDC
- [ ] All actions SHA-pinned with version comments
- [ ] Update bot has a minimum release age; CI installs from the lockfile
- [ ] `commitlint` runs on PRs
- [ ] Tests run against real Postgres/Redis (not mocks)
- [ ] Bundle size, Lighthouse, axe-core checks run on frontend
- [ ] `pip-audit` / `npm audit` / `trivy` / `trufflehog` configured
- [ ] Docker build validates exclusions
- [ ] The shipped image is built once, in the release workflow, and scanned, tested, and deployed by digest as jobs of that one run
- [ ] CI failure on `main` notifies the team channel
- [ ] If jobs skip by change type: skipping is a job-level `if:`, doubt means "run", and a required gate job that cannot pass by being skipped runs last
- [ ] If checks run on self-hosted runners: the deploy job alone is hosted and alone reads the deploy credential (pinned by a test); a failing change and an absent runner were each shown to block a merge
- [ ] `release-please-config.json` exists without `target-branch` at root
- [ ] `release.yml` passes `target-branch: main` as action input
- [ ] release-please uses a GitHub App token (or an expiring fine-grained PAT), not `GITHUB_TOKEN`
- [ ] GitHub setting "Allow GitHub Actions to create and approve PRs" is **off** (release-please runs on the App token); if it must be on, `main` requires a code-owner or named-human review so a workflow cannot approve its own PR (probed)
- [ ] The release workflow triggers on `release: [published]` and its deploy job `needs` the scan and start-test jobs
- [ ] `deploy-only.yml` exists for emergency manual dispatch
- [ ] End-to-end test: commit → PR → main → Release PR → merge → Release → deploy of the digest CI built

## See also

- `pipeline-foundation.md` — what has to be in place before CI matters
- `deploy-and-health.md` — what `deploy.yml` triggers
- `devops-gotchas.md` — the release-please + token traps, skipped required checks (#36)
- `trust-boundaries.md` — untrusted content and agents in CI
- `verification.md` — the "verify in the environment that matters" rule
