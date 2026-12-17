# Variant: one container, SQLite, static UI

Use when the app is small (a demo, an internal tool, a portfolio project): FastAPI serves
the API **and** the static UI, and SQLite lives on a volume. No nginx, no PostgreSQL.

## Dockerfile outline

```dockerfile
# syntax=docker/dockerfile:1
FROM python:3.12-slim AS builder
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=never PIP_NO_CACHE_DIR=1
RUN pip install uv
WORKDIR /app/backend
COPY backend/pyproject.toml backend/uv.lock backend/.python-version ./
RUN uv sync --frozen --no-dev --no-install-project      # lockfile only; no dev tools in the image

FROM python:3.12-slim
ENV PATH="/app/backend/.venv/bin:$PATH" PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 \
    DATABASE_PATH=/data/app.sqlite
RUN useradd --system --uid 10001 --home-dir /app app && mkdir -p /data && chown app /data
WORKDIR /app/backend
COPY --from=builder /app/backend/.venv ./.venv
COPY backend/app ./app
COPY data/clean /app/data/clean              # seed data; copy every runtime data directory
USER app
VOLUME /data
EXPOSE 8000
HEALTHCHECK --interval=15s --timeout=4s --start-period=10s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/api/health', timeout=3).status==200 else 1)"
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

## Compose

```yaml
services:
  app:
    build: .
    ports: ["8000:8000"]
    env_file: [{path: .env, required: false}]   # optional: the app runs without secrets
    volumes: ["app-data:/data"]
volumes:
  app-data:
```

## Points that matter

- **One worker.** SQLite allows one writer; do not add `--workers N`. Use a connection per request.
- **Seed on first start** only when the database is empty, so restarts keep data;
  `docker compose down` keeps the volume, `down -v` deletes it.
- **Non-root user owns `/data`**, created in the image before `USER`.
- **Every runtime directory needs a `COPY`.** A directory added later (for example demo
  seed overlays) that is missing from the image fails only inside the container; after
  adding one, run `docker compose up --build` and check `/api/health`.
- **Optional secrets.** API keys come from `.env` (git-ignored); the app starts without
  them and reports "AI not configured" instead of failing.
- **Windows.** Docker Desktop must be running (error: `dockerDesktopLinuxEngine` pipe not
  found); run compose from the folder that contains `docker-compose.yml`
  (`no configuration file provided: not found` otherwise).
- Healthcheck uses the interpreter already in the image, so no `curl` is installed.
