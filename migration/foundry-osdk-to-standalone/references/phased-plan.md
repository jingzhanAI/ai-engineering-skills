# Phased migration plan

Each phase leaves the repository verifiable and is one reviewable commit.

| Phase | Work | Verify |
| --- | --- | --- |
| 0. Clean | Remove platform config, env files, registry config, template leftovers; add `.env.example`; rewrite README | Scanner shows only code-usage findings; no identifiers in tracked files |
| 1. Backend | Models + first migration, endpoints per hook, `rules.py`, cursor pagination, idempotent fictional seed | pytest (SQLite with foreign keys on); migration SQL generated for PostgreSQL |
| 2. Data layer | `api/types.ts`, `api/client.ts`, `api/hooks.ts`; swap provider; delete OAuth client and callback; `/api` dev proxy; regenerate lockfile from the public registry | typecheck, lint, tests, build; run both servers and load the UI |
| 3. Docker | Images, Compose, nginx same-origin proxy, health checks, migrate-on-start | `compose up --wait`, smoke test, restart persistence, real PostgreSQL |
| 4. Auth | Users table, password hashing, JWT cookie sessions, roles replacing platform permissions | Auth tests (expired, tampered, `alg: none`, inactive user); browser E2E |
| 5. CI | Secret scan, backend + migrations, frontend, Docker smoke | Green first run; each check seen failing once |
| 6. Publish | Isolated history, push guard, review | `scan-foundry-artifacts.sh --check` exit 0; history verification |

## Decisions to confirm with the user

- Hosting target and whether authentication is in scope now.
- Whether to keep the original branch locally (usually yes) and where to publish.
- Repository visibility and license (blocked until ownership of generated code is confirmed).
- Commit identity for publication (noreply address).

## Pitfalls seen in practice

- The private SDK cannot be installed, so typecheck the new code only after the swap.
- Removing the `.env` files breaks the old app immediately; expected until phase 2.
- Unit tests pass while the browser flow fails: cache invalidation on login removed the
  query the root component subscribed to. Keep a browser end-to-end test.
- SQLite hides foreign key and time zone behavior; verify on PostgreSQL.
