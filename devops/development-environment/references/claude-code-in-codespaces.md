# Claude Code in a dev container / codespace

## Install

- Preferred: the dev container feature
  `"ghcr.io/anthropics/devcontainer-features/claude-code:1": {}` (also adds the VS Code
  extension). It installs with npm, so include the node feature too.
- Manual: `npm install -g @anthropic-ai/claude-code`, or the native installer described
  in the official Claude Code documentation.

## Authenticate

| Method | How | Where the credential lives |
| --- | --- | --- |
| Claude subscription | run `claude`, then `/login`, follow the prompts | inside the codespace; repeat per new codespace |
| API key | Codespaces secret `ANTHROPIC_API_KEY`, scoped to the repository | GitHub's encrypted secret store |

Never put API keys in `.env`, `devcontainer.json`, code, or commits.

## Use safely

- Start `claude` in the repository root so it sees the project's own instructions
  (for example `CLAUDE.md`).
- It can read workspace files, including `.env`; keep production secrets out of
  development codespaces.
- Review proposed commands that publish or delete (`git push`, `gh repo ...`,
  `docker volume rm`) before approving.
- Privileged operations (Docker-in-Docker builds) may be blocked by its permission
  settings; approve them deliberately rather than bypassing.
