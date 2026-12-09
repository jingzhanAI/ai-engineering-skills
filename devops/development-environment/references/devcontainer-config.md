# Dev container configuration choices

## Base image and features

| Need | Choice | Notes |
| --- | --- | --- |
| Python | `mcr.microsoft.com/devcontainers/python:<major>-<py>-<debian>` | Pin image major and Python minor to `.python-version`; list tags at `https://mcr.microsoft.com/v2/devcontainers/python/tags/list` |
| Node | `ghcr.io/devcontainers/features/node:<major>` with `"version": "<nvmrc major>"` | Feature majors change inputs; read the feature's `devcontainer-feature.json` |
| Docker + Compose v2 | `ghcr.io/devcontainers/features/docker-in-docker:<major>` | Prefer Debian bookworm base for DinD stability |
| uv / other CLIs | install an exact version in `post-create.sh` (`pip install --user uv==X.Y.Z`) | Same version as CI |
| Claude Code | `ghcr.io/anthropics/devcontainer-features/claude-code:1` | npm-based; install after the node feature |

Check feature metadata before relying on options:
`https://raw.githubusercontent.com/<org>/<repo>/main/src/<feature>/devcontainer-feature.json`.

## Lifecycle commands

| Hook | Runs | Use for |
| --- | --- | --- |
| `onCreateCommand` | once, during prebuild | heavy, secret-free setup cached by prebuilds |
| `postCreateCommand` | once, after creation, secrets available | `.env` generation, dependency install |
| `postStartCommand` | every start | lightweight checks; avoid starting paid workloads by default |

Example `post-create.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash .devcontainer/init-env.sh            # or the skill's generic scripts/init-env.sh
python -m pip install --user --quiet "uv==<version>"
export PATH="$HOME/.local/bin:$PATH"
(cd backend && uv sync --frozen)
(cd frontend && npm ci --no-fund --no-audit)
echo "Setup complete. Nothing is running yet."
```

Run the generic bootstrapper like this (keys depend on the project):

```bash
bash scripts/init-env.sh --secret JWT_SECRET --secret DEMO_PASSWORD:12 \
  --secret POSTGRES_PASSWORD:16 --https-flag COOKIE_SECURE \
  --set 'DATABASE_URL=postgresql+psycopg://app:{{POSTGRES_PASSWORD}}@localhost:5432/app'
```

Use hex secrets when a value is embedded in a URL (base64 `+/=` break URLs).

## Ports

- `forwardPorts` + `portsAttributes` labels make the Ports tab self-explanatory.
- `onAutoForward: ignore` for internal services (databases).
- Give the dev server its own port (`DEV_SERVER_PORT`) so it can run beside the Compose
  frontend; keep the local default unchanged.

## Hot-reload mode next to Compose

Publish the database only for development with an override file instead of editing the
main Compose file:

```yaml
# docker-compose.dev.yml
services:
  db:
    ports: ["127.0.0.1:5432:5432"]
```

`docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d db`, then run the
API and dev server natively. Stop the Compose backend first if it uses the same port.

## Secrets

- `.env` stays git-ignored; CI fails if any `.env*` other than `.env.example` is tracked.
- Prefer Codespaces secrets (Settings → Codespaces → Secrets, scoped to the repository);
  they appear as environment variables during `postCreateCommand`.
- Never print generated secrets in creation logs; tell the user the command to read one.

## Line endings

Windows checkouts can turn `*.sh` into CRLF and break them inside Linux containers.
Add `.gitattributes`: `*.sh text eol=lf`.
