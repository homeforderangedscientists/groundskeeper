# Pipeline Foundation

> Trunk-based branching, conventional commits, ignore files, version management, and local dev parity. Before any CI, any deploy, any release automation — this has to be in place. Track A (self-hosted VPS + Docker) and Track B (PaaS + BaaS) share this layer.

## The six pipeline rules (from the DevOps playbook)

Pin these above your desk:

1. **Catch bugs at the nearest wall.** A bug in CI is 10× cheaper than prod. A bug on your laptop is 10× cheaper than CI. Every new wall catches a class of bugs that's otherwise invisible.
2. **Every deploy must be answerable.** "What's in production right now?" must always have a precise answer: real git SHA in the health endpoint, deploy manifest on the server, a notification trail, a scripted rollback path.
3. **Fail loudly at known boundaries.** Silent failures are the enemy. If a step can't do its job, fail the whole pipeline with a clear error. Defensive retries and graceful degradation are for production behavior, not CI.
4. **The pipeline must also lint itself.** Workflows that don't parse, shell scripts with injection bugs, commit messages that break automation — these are bugs in your CI/CD *code*. Add a linter for them.
5. **Documentation is part of the build.** A runbook that points at a deleted script is worse than no runbook. Docs are checked, linked, and updated in the same PRs as the code they describe.
6. **Don't skip the boring work.** Conventional commits, SHA-pinning actions, writing retros, filing follow-up issues — every shortcut here is paid back with interest.

## Foundation checklist

### Trunk-based branching
- **One long-lived branch:** `main`, which is also the default branch. Everything else is short-lived.
- **Feature branches** off `main`, merged back by pull request, usually within a day or two. Small PRs are the unit agents produce best and humans review best.
- **`main` is not production.** Production is the last published Release. The release tool (below) opens a Release PR against `main`; merging it cuts the tag, and the tag is what deploys. That gap is the release control a `develop` branch used to provide, without a second branch to reconcile.
- **`main` gets branch protection:** require a pull request, require status checks, and require an approving review from a human or code owner who is not the author. With agents opening PRs, that last rule is the difference between a gate and a formality — an agent must not be able to approve its own work, directly or through a workflow token (see `ci-and-release.md`).
- **Probe it** — a protection nobody has queried is a belief (`audits.md`):
  ```bash
  gh api "repos/{owner}/{repo}/branches/main/protection"   # classic protection: expect an object, not 404
  gh api "repos/{owner}/{repo}/rules/branches/main"        # rulesets: expect a non-empty array
  ```
- *Why trunk, when earlier editions said git-flow:* three entries in `devops-gotchas.md` (#9 default-branch confusion, #14 squash-merge divergence, #15 evil merges) are all costs of keeping `develop` and `main` in step. For a solo developer or small fleet shipping frequent small PRs, the second branch bought a staging concept the Release PR already provides. *When git-flow is still right:* several supported release lines at once, or a regulated release train where `main` must only ever hold audited code. If you use it, read those three gotchas first and make `develop` the default branch before wiring release automation.

### Conventional commits
- Every commit message is `type(scope): subject` — `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`, `ci:`, `build:`, `perf:`.
- Subjects start with a lowercase letter (commitlint `subject-case` rule). Put issue IDs in parens at the end: `fix(ci): target main branch (JIRA-153)`, not `fix(ci): JIRA-153 target main branch`.
- Commitlint runs on PRs. `@commitlint/config-conventional` is the default rule set.
- *Why:* release-please reads commit messages to decide version bumps and changelog sections. Non-conforming commits are silently skipped.

### Ignore files
- **`.gitignore`** excludes `.env`, `__pycache__`, `node_modules`, `*.log`, `logs/`, build artifacts, editor junk, `.DS_Store`, coverage reports.
- **`.dockerignore`** is aggressive — default is not enough. Exclude `.git`, `node_modules`, `__pycache__`, tests, docs, CI config, `.env*`. Verify the build context stays small. BuildKit (the default builder) reports it as a `transferring context` line, not the legacy "Sending build context to Docker daemon" message older guides tell you to look for:
  ```bash
  docker build --progress=plain . 2>&1 | grep 'transferring context'   # want well under ~50MB for a small project
  ```
- Add a CI step that verifies the built image doesn't contain `.git` or `node_modules` — regression protection.

### VERSION file
- Single `VERSION` file at repo root, one line, semver.
- **Everything else reads it.** Frontend footer, backend `/api/v1/health`, Docker label, changelog. A `scripts/sync-version.py` or equivalent updates any place that can't read it directly.
- *Anti-pattern:* scattering `version = "1.2.3"` across four files and remembering to update each. You won't remember.
- *Track B specifically:* do **not** rely on `import.meta.env.npm_package_version` — it's unreliable across npm/Vite combinations. Read `package.json` directly with `readFileSync` at config-eval time and inject via Vite's `define:`.

### Multi-stage Dockerfiles (Track A)
- **Stage 1 — dependencies:** install only what's needed for the build and test stages.
- **Stage 2 — test:** used by CI, not by prod. Runs the test suite inside the image.
- **Stage 3 — production:** the image that ships. Minimal, non-root user, healthcheck.
- **Build it once.** CI builds the production stage, tests and scans *that image*, pushes it to a registry, and every environment pulls it by digest. A second build on the server is a different artifact that nothing verified (`deploy-and-health.md`).
- Accept `--build-arg GIT_REV` so CI can stamp the image with git metadata. **Pass `--build-arg` directly on `docker compose build`; do not rely on compose YAML `${GIT_REV:-unknown}` substitution** — it's unreliable. See `devops-gotchas.md`.
- Run as non-root. `USER appuser` near the end of the production stage.

### Local dev compose parity
- `docker-compose.yml` starts the full stack locally — backend, frontend, DB, cache, any sidecars.
- **Local and CI and prod run the same image paths.** If local uses SQLite and CI uses Postgres, that's a parity gap waiting to ship you a "works on my machine" bug. See `verification.md` *Verify in the environment that matters.*
- `docker-compose.prod.yml` is the blue-green production variant — separate service names (`backend-blue`, `backend-green`), same image definitions.
- `.env.example` is committed with safe defaults. `.env` is **not** committed.

### Release anchor
- Once the foundation is in place, create one explicit Release on `main` (a tag plus a GitHub Release). This is the anchor release-please bootstraps from (see `ci-and-release.md` — without one it walks history to the beginning of the repo).

## Phase 0 verification (before moving on)

- [ ] `main` is the default branch and the only long-lived one
- [ ] `main` has branch protection, including a non-author review — and the probe above returns the protection object
- [ ] `.gitignore` excludes the standard noise
- [ ] `.dockerignore` is aggressive; `transferring context` is small
- [ ] `VERSION` file exists and all places that display version read it
- [ ] Conventional commits enforced via commitlint
- [ ] Last 10 commits are actually conventional
- [ ] `docker compose up` starts the full stack locally
- [ ] `docker compose down` cleans up without errors
- [ ] Local `/health` endpoint responds

## See also

- `ci-and-release.md` — what runs on every push once the foundation exists
- `deploy-and-health.md` — the deploy script and health endpoints
- `devops-gotchas.md` — the traps that will bite you
- `workspace.md` — where project facts live (CLAUDE.md et al.)
