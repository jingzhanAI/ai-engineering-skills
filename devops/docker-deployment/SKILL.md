---
name: docker-deployment
description: Package a web application (SPA frontend, API backend, PostgreSQL) with Docker and Docker Compose - multi-stage images, nginx serving the SPA and proxying the API, health-ordered startup, migrations on start, persistent volumes, fail-closed secrets, and an end-to-end smoke test. Use when containerizing an app or debugging a Compose stack.
---

# Docker Deployment

Outcome: `cp .env.example .env && docker compose up --build -d` starts a healthy stack
on any machine, data survives restarts, required secrets are enforced, and a smoke test
proves the stack works through the same entry point a browser uses.

## Workflow

1. **Images.** Multi-stage frontend (build with Node, serve with nginx); backend image
   with locked dependencies, non-root user, healthcheck, entrypoint that migrates, then
   serves. Read [references/images.md](references/images.md).
2. **Compose stack.** Health-ordered `depends_on`, named volume for the database,
   `${VAR:?message}` for required secrets, defaults for the rest, dev-only behavior in
   an override file. Read [references/compose-stack.md](references/compose-stack.md).
3. **Single entry point.** nginx serves the SPA with history fallback and proxies `/api`
   to the backend, so the browser sees one origin. Start from
   [assets/nginx-spa-proxy.conf](assets/nginx-spa-proxy.conf).
4. **Smoke test.** Adapt [assets/smoke-test.template.sh](assets/smoke-test.template.sh);
   run it locally and in CI. Confirm it fails when it should (e.g. wrong password).
4b. **Small app, no PostgreSQL?** One container with FastAPI serving the static UI and
   SQLite on a volume: [references/single-container-sqlite.md](references/single-container-sqlite.md).
5. **Verify on the real database engine.** Tests on SQLite miss PostgreSQL behavior
   (foreign keys, time zones). Known failure modes and fixes:
   [references/troubleshooting.md](references/troubleshooting.md).

## Verify

```sh
docker compose up --build -d --wait --wait-timeout 180   # all services healthy
docker compose ps
bash scripts/smoke-test.sh                               # project copy of the template
docker compose restart backend                           # data persists, seed skipped
```

To test without disturbing a running stack, use another project name and ports:
`COMPOSE_PROJECT_NAME=x-check FRONTEND_PORT=18080 BACKEND_PORT=18000 docker compose up ...`,
then `docker compose down --volumes` for that project only.

## Cautions

- `docker compose down -v` deletes database volumes; use plain `down` unless the user
  wants the data gone.
- Compose interpolates the whole file even for `down`, so required variables must be
  set (any placeholder works for `down`).
