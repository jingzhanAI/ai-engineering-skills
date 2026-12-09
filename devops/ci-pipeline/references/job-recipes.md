# Job recipes

Replace `<sha>` pins with the output of `scripts/resolve-action-pin.sh`.

## Secret scan

```yaml
secrets:
  runs-on: ubuntu-latest
  timeout-minutes: 10
  steps:
    - uses: actions/checkout@<sha> # vX
      with:
        fetch-depth: 0            # full history, not just the last commit
        persist-credentials: false
    - name: No environment files are committed
      run: |
        tracked="$(git ls-files | grep -E '(^|/)\.env($|\.)' | grep -vx '.env.example' || true)"
        [ -z "$tracked" ] || { echo "::error::Env files must not be committed: $tracked"; exit 1; }
        if grep -nE '^(JWT_SECRET|DEMO_PASSWORD)=.+' .env.example; then
          echo "::error::.env.example must keep secret values empty"; exit 1
        fi
    - name: gitleaks
      run: |
        docker run --rm -v "$PWD:/repo:ro" \
          -e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0='*' \
          ghcr.io/gitleaks/gitleaks@sha256:<digest> git /repo --redact --no-banner --verbose
```

`safe.directory` avoids git's "dubious ownership" error when the container user differs
from the checkout owner. Get the digest with `docker pull` +
`docker image inspect --format '{{index .RepoDigests 0}}'`.

## Backend: tests + migrations on the real database (Python/uv + PostgreSQL)

```yaml
backend:
  runs-on: ubuntu-latest
  defaults: { run: { working-directory: backend } }
  services:
    postgres:
      image: postgres:16-alpine
      env: { POSTGRES_USER: app, POSTGRES_PASSWORD: ci-only-password, POSTGRES_DB: app }
      ports: ["5432:5432"]
      options: >-
        --health-cmd "pg_isready -U app -d app"
        --health-interval 5s --health-timeout 3s --health-retries 10
  env:
    DATABASE_URL: postgresql+psycopg://app:ci-only-password@localhost:5432/app
  steps:
    - uses: actions/checkout@<sha> # vX
      with: { persist-credentials: false }
    - uses: astral-sh/setup-uv@<sha> # vX
      with: { version: "<exact uv>", enable-cache: true, cache-dependency-glob: backend/uv.lock }
    - run: uv sync --frozen
    - run: uv run pytest
    - name: Migrations up, down, up
      run: |
        uv run alembic upgrade head
        uv run alembic downgrade base
        uv run alembic upgrade head
    - name: Seed (foreign keys enforced)
      run: uv run python -m app.seed
```

Down-migrations are exercised, and seeding on PostgreSQL catches insert-order bugs that
SQLite tests miss.

## Frontend

```yaml
frontend:
  runs-on: ubuntu-latest
  defaults: { run: { working-directory: frontend } }
  steps:
    - uses: actions/checkout@<sha> # vX
      with: { persist-credentials: false }
    - uses: actions/setup-node@<sha> # vX
      with:
        node-version-file: frontend/.nvmrc
        cache: npm
        cache-dependency-path: frontend/package-lock.json
    - run: npm ci --no-fund --no-audit
    - run: npm run typecheck
    - run: npm run lint
    - run: npm run test
    - run: npm run build
```

## Docker end to end

```yaml
docker:
  needs: [backend, frontend]
  runs-on: ubuntu-latest
  steps:
    - uses: actions/checkout@<sha> # vX
      with: { persist-credentials: false }
    - run: |
        echo "JWT_SECRET=$(openssl rand -base64 48)" >> "$GITHUB_ENV"
        echo "DEMO_PASSWORD=$(openssl rand -hex 16)" >> "$GITHUB_ENV"
        echo "POSTGRES_PASSWORD=$(openssl rand -hex 16)" >> "$GITHUB_ENV"
    - run: docker compose up --build --detach --wait --wait-timeout 180
    - run: bash scripts/smoke-test.sh
    - if: failure()
      run: docker compose logs --no-color
    - if: always()
      run: docker compose down --volumes
```

## Simulate locally before pushing

```sh
COMPOSE_PROJECT_NAME=ci-check FRONTEND_PORT=18080 BACKEND_PORT=18000 \
JWT_SECRET=$(openssl rand -base64 48) DEMO_PASSWORD=$(openssl rand -hex 16) \
POSTGRES_PASSWORD=$(openssl rand -hex 16) \
  docker compose up --build --detach --wait --wait-timeout 180
APP_URL=http://localhost:18080 bash scripts/smoke-test.sh
COMPOSE_PROJECT_NAME=ci-check docker compose down --volumes
```
