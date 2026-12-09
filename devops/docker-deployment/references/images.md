# Images

## Frontend: build with Node, serve with nginx

```dockerfile
FROM node:<major>-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-fund --no-audit          # cached until the lockfile changes
COPY . .
RUN npm run build

FROM nginx:<version>-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=10s --timeout=3s --retries=5 CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
```

The final image has no Node and no source. `.dockerignore`: `node_modules`, `dist`, `.env*`.

## Backend: locked dependencies, non-root, migrate then serve (Python + uv)

```dockerfile
FROM python:<py>-slim
COPY --from=ghcr.io/astral-sh/uv:<exact-version> /uv /bin/uv
ENV PYTHONUNBUFFERED=1 UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never UV_PROJECT_ENVIRONMENT=/app/.venv PATH="/app/.venv/bin:$PATH"
WORKDIR /app
COPY pyproject.toml uv.lock .python-version ./
RUN uv sync --frozen --no-dev --no-install-project   # dependency layer cached
COPY alembic.ini start.sh ./
COPY alembic ./alembic
COPY app ./app
RUN useradd --system --no-create-home app
USER app
EXPOSE 8000
HEALTHCHECK --interval=10s --timeout=3s --start-period=20s --retries=5 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/api/health')"
CMD ["sh", "start.sh"]
```

`start.sh`:

```sh
#!/bin/sh
set -e
alembic upgrade head
if [ "${SEED_DEMO_DATA:-false}" = "true" ]; then python -m app.seed; fi   # idempotent seed
exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips="*"
```

`exec` makes uvicorn PID 1 so it receives stop signals. Running `CMD ["sh", "start.sh"]`
avoids needing the executable bit. `.dockerignore`: `.venv`, `__pycache__`, `tests`,
`.env`, `*.db`.

## Rules of thumb

- Copy lockfiles first, install, then copy source: code edits do not reinstall dependencies.
- Pin base image tags (and tool images like uv) to exact versions; let Dependabot's
  `docker` ecosystem propose updates.
- One process per container; healthchecks that hit a real endpoint.
- Seed scripts must be idempotent (skip when data exists) and create demo users only
  when a demo password is explicitly provided.
