---
name: ci-pipeline
description: Build a hardened GitHub Actions CI pipeline for a full-stack app - least-privilege tokens, SHA-pinned actions, secret scanning, backend tests with real database migrations, frontend checks, a Docker Compose end-to-end job, and Dependabot with a release cooldown. Use when creating or reviewing GitHub Actions workflows or Dependabot config.
---

# CI Pipeline (GitHub Actions)

Outcome: every push and pull request proves the code is secret-free, tested against
the real database engine, buildable, and working end to end, using only pinned,
reviewed third-party code.

## Workflow

1. **Harden the workflow skeleton** (permissions, concurrency, pinning, credentials).
   Read [references/workflow-hardening.md](references/workflow-hardening.md).
2. **Pin each action** to the newest release at least 14 days old:
   `scripts/resolve-action-pin.sh <owner/repo> 14 [major]` prints the `uses:` line.
   Then read that commit's `action.yml` to confirm the inputs you use exist.
3. **Add jobs** from [references/job-recipes.md](references/job-recipes.md): secret scan,
   backend (unit tests + migrations up/down/up + seed on the real database), frontend
   (typecheck, lint, test, build), Docker (compose `--wait` + smoke test).
4. **Configure Dependabot** with cooldown and grouping; triage its first wave of major
   updates deliberately. Read [references/dependabot.md](references/dependabot.md).
5. **Validate before pushing**: parse the YAML, run each job's commands locally
   (an isolated Compose project for the Docker job), and make the smoke test fail once
   on purpose.

## Principles

- CI generates throwaway secrets per run (`openssl rand`) instead of storing them.
- Jobs reuse project scripts (smoke test, migrations) so local and CI behavior match.
- A green CI must mean something: every check was observed failing when it should.
- Pushing to trigger CI publishes code; get approval first.
