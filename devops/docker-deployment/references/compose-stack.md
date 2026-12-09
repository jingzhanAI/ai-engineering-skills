# Compose stack

```yaml
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-app}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-change-me}
      POSTGRES_DB: ${POSTGRES_DB:-app}
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $${POSTGRES_USER} -d $${POSTGRES_DB}"]
      interval: 5s
      timeout: 3s
      retries: 10
    restart: unless-stopped

  backend:
    build: ./backend
    environment:
      DATABASE_URL: postgresql+psycopg://${POSTGRES_USER:-app}:${POSTGRES_PASSWORD:-change-me}@db:5432/${POSTGRES_DB:-app}
      JWT_SECRET: ${JWT_SECRET:?Set JWT_SECRET in .env (see .env.example)}
      COOKIE_SECURE: ${COOKIE_SECURE:-false}
      SEED_DEMO_DATA: ${SEED_DEMO_DATA:-true}
      DEMO_PASSWORD: ${DEMO_PASSWORD:-}
    depends_on:
      db: { condition: service_healthy }
    ports: ["${BACKEND_PORT:-8000}:8000"]
    restart: unless-stopped

  frontend:
    build: ./frontend
    depends_on:
      backend: { condition: service_healthy }
    ports: ["${FRONTEND_PORT:-8080}:80"]
    restart: unless-stopped

volumes:
  pgdata:
```

## Why each piece

| Piece | Purpose |
| --- | --- |
| `${VAR:?message}` | Compose refuses to start without the secret and says how to fix it |
| `${VAR:-default}` | Non-secret defaults keep `.env` short |
| `$${VAR}` in healthcheck | Escapes Compose interpolation; the container shell expands it |
| `condition: service_healthy` | Backend starts after the DB accepts connections; frontend after the API is healthy |
| Named volume | Data survives `down` and rebuilds; only `down -v` deletes it |
| Port variables | Run a second copy (CI check, simulation) without port conflicts |
| DB port not published | Database reachable only on the Compose network |

## Development override

```yaml
# docker-compose.dev.yml — publish the DB to this machine only
services:
  db:
    ports: ["127.0.0.1:5432:5432"]
```

`docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d db`.

## `.env.example`

Commit it with comments and empty secret values; real `.env` is git-ignored. Use hex
secrets for values embedded in URLs (`openssl rand -hex 16`).

## Useful commands

```sh
docker compose up --build -d --wait --wait-timeout 180
docker compose logs backend --tail 50
docker compose exec backend python -m app.users list
docker compose exec db pg_dump -U app app > backup.sql
COMPOSE_PROJECT_NAME=isolated-check docker compose up ...   # separate containers, network, volumes
```
