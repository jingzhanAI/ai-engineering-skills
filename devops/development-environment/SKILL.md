---
name: development-environment
description: Set up a reproducible development environment with a dev container for GitHub Codespaces or VS Code (toolchain pins, Docker-in-Docker, port forwarding, generated secrets), and make web apps with cookie auth work behind forwarded HTTPS URLs. Use when adding or fixing .devcontainer configuration or Codespaces support.
---

# Development Environment (Dev Containers / Codespaces)

Outcome: opening the repository in a codespace (or "Reopen in Container") yields the
project's exact toolchain, a generated `.env`, and installed locked dependencies, with
nothing started, while the existing local workflow keeps working unchanged.

## Workflow

1. **Inventory pins**: language versions (`.python-version`, `.nvmrc`), tool versions used
   in CI, Docker Compose usage, ports, and how the app authenticates.
2. **Write `.devcontainer/devcontainer.json`** from
   [assets/devcontainer.template.jsonc](assets/devcontainer.template.jsonc). Details and
   choices: [references/devcontainer-config.md](references/devcontainer-config.md).
3. **Bootstrap secrets** in `postCreateCommand` with `scripts/init-env.sh` (creates
   `.env` from `.env.example`, prefers Codespaces secrets, never overwrites or prints).
4. **Check the app behind forwarded URLs**: host checks, Secure cookies, same-origin API
   calls. Read [references/codespaces-networking.md](references/codespaces-networking.md)
   whenever the app has a dev server, cookies, CORS, or OAuth redirects.
5. **Document** setup, cost, and a first-run checklist in the README; see
   [references/local-vs-codespaces.md](references/local-vs-codespaces.md). For AI coding
   assistants in the container, see
   [references/claude-code-in-codespaces.md](references/claude-code-in-codespaces.md).

## Decisions that usually hold

- One dev container plus Docker-in-Docker for `docker compose`, rather than rewriting the
  app's Compose file into a dev-container Compose setup.
- `postCreateCommand` prepares; it does not start services (saves core-hours).
- Platform-specific behavior goes behind `CODESPACES=true` or a dev-only override file,
  so local behavior does not change.
- Ports stay private; the browser talks to one origin (the frontend port) only.

## Verify

- Locally: run `init-env.sh` cases (fresh, rerun, injected secret, weak secret); send
  a request with `Host: x-5173.app.github.dev` to the dev server with and without
  `CODESPACES=true`; put an HTTPS reverse proxy with an `*.app.github.dev` hostname in
  front of the stack and run the login flow (see codespaces-networking.md).
- Building the dev container needs a privileged Docker-in-Docker container and the
  devcontainer CLI; ask before running it, or verify in a real codespace with the
  README checklist.
