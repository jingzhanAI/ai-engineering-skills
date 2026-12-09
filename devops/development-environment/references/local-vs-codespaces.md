# Local development vs GitHub Codespaces

| Aspect | Local (Windows/macOS) | GitHub Codespaces |
| --- | --- | --- |
| Machine | Your computer | Linux VM in GitHub's cloud, VS Code attached |
| Toolchain | Installed by hand, drifts | Declared in `devcontainer.json`, identical for everyone |
| App URL | `http://localhost:<port>` | `https://<name>-<port>.app.github.dev` |
| Access | Your machine | Private ports: you, signed in to GitHub |
| Docker | Docker Desktop | Docker-in-Docker inside the codespace |
| Secrets | `.env` you edit | `.env` generated on create, or Codespaces secrets |
| Cookies | `Secure=false` over HTTP | `Secure=true` over HTTPS |
| Data | Docker volumes on your disk | Volumes on the codespace disk; kept on stop, **lost on delete** |
| Line endings | CRLF risk on Windows | LF |
| Cost | Free | Core-hours while running + GB-months while it exists |

## Cost notes for the README

Check GitHub's current billing page; typical personal-account terms:

- Compute is billed per **core-hour** while running: a 4-core machine uses 4 per hour.
  The GitHub Free allowance (120 core-hours/month) is about 30 hours of 4-core use.
- Storage is billed per **GB-month** while a codespace exists, even when stopped
  (images and database volumes count). Free allowance: 15 GB-month.
- Personal accounts default to a $0 spending limit: codespaces stop when the allowance
  is used up.
- Advice: stop codespaces when done, lower the idle timeout, delete old codespaces,
  back up data (`pg_dump`) before deleting.

## First-run checklist template

1. Services healthy (`docker compose ps`).
2. App port opens over `https://…app.github.dev`.
3. Wrong password → error message; right password → workspace.
4. Reload keeps the session; sign out returns to login.
5. Role restrictions still apply.
6. Hot reload: editing a component updates the dev-server page.
7. Smoke test script passes.
