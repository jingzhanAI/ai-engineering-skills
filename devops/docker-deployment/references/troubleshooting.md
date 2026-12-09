# Troubleshooting (real failures and fixes)

| Symptom | Cause | Fix |
| --- | --- | --- |
| Backend restarts; `ForeignKeyViolation` during seed | ORM models with `ForeignKey` but no `relationship()` give SQLAlchemy no insert order; SQLite tests passed because SQLite ignores foreign keys by default | Insert parents first and `flush()` per group; enable `PRAGMA foreign_keys=ON` in SQLite tests |
| `alembic`: `ModuleNotFoundError: No module named 'app'` | `alembic/env.py` imports the app package, which is not on `sys.path` | `prepend_sys_path = .` in `alembic.ini` |
| `sh: start.sh: not found` or `\r` errors | Script checked out with CRLF on Windows | `.gitattributes`: `*.sh text eol=lf` |
| `required variable X is missing a value` on `down` | Compose interpolates the file for every command | Set the variable (any value for `down`) or keep `.env` present |
| `failed to copy: httpReadSeeker ... EOF` while pulling | Transient registry/CDN network error | Retry; not a Dockerfile problem |
| Container `unhealthy`, dependents never start | Healthcheck failing (often app crash) | `docker compose logs <service>`; fix root cause rather than loosening the healthcheck |
| Deep links return 404 | nginx serves files only | `try_files $uri $uri/ /index.html;` |
| Logged in but API calls 401 behind HTTPS | Cookie `Secure` mismatch or API on another origin | Same-origin `/api` proxy; `COOKIE_SECURE=true` over HTTPS |
| Timestamps lose time zone in tests | SQLite stores naive datetimes | Use `DateTime(timezone=True)` and verify on PostgreSQL |

## Debug order

1. `docker compose ps` — which service is unhealthy?
2. `docker compose logs <service> --tail 100` — first error, not the last.
3. Reproduce the failing step inside the container (`docker compose exec ...`).
4. Fix the cause, then add a test that would have caught it (e.g. foreign keys on).
