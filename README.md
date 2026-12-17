# AI Engineering Skills

A reusable collection of AI engineering skills, architectural patterns, and development
workflows for building intelligent, ontology-driven, and data-intensive applications.

Each skill is a folder with a `SKILL.md` (YAML frontmatter + instructions) and optional
`references/`, `scripts/`, and `assets/`. The format works with Claude Code and other
agents that support Agent Skills: the agent reads each skill's name and description,
loads `SKILL.md` when a task matches, and opens references or runs scripts only when needed.

## Catalog

| Skill | Use it to |
| --- | --- |
| [devops/secure-repository-migration](devops/secure-repository-migration/SKILL.md) | Publish code without its sensitive history: orphan branch, noreply identity, push guard, pre-publication review |
| [devops/development-environment](devops/development-environment/SKILL.md) | Dev containers / GitHub Codespaces with generated secrets, and apps with cookie auth behind forwarded HTTPS URLs |
| [devops/docker-deployment](devops/docker-deployment/SKILL.md) | SPA + API + PostgreSQL with Docker Compose, nginx same-origin proxy, health-ordered startup, smoke test |
| [devops/ci-pipeline](devops/ci-pipeline/SKILL.md) | Hardened GitHub Actions: SHA pins, secret scan, real-database migrations, Compose end-to-end job, Dependabot cooldown |
| [migration/foundry-osdk-to-standalone](migration/foundry-osdk-to-standalone/SKILL.md) | Move a Palantir Foundry OSDK React app to React + FastAPI + PostgreSQL |
| [backend/fastapi-cookie-jwt-auth](backend/fastapi-cookie-jwt-auth/SKILL.md) | Username/password auth with JWTs in httpOnly cookies, roles, and correct React session handling |
| [backend/rules-first-ai-ranking](backend/rules-first-ai-ranking/SKILL.md) | Add LLM ranking where code decides who is allowed and the model only ranks the eligible: strict validation, no fallback, no-candidates short-circuit, provenance |
| [backend/reviewable-change-workflow](backend/reviewable-change-workflow/SKILL.md) | Named transactional actions with audit, stale-proposal detection, approval that re-checks rules, throwaway database branches |
| [frontend/chic-app-style](frontend/chic-app-style/SKILL.md) | Editorial, hospitality-grade UI style: ivory, aubergine, serif display, fine rules |
| [quality/automation-script-testing](quality/automation-script-testing/SKILL.md) | Prove scripts and checks correct: both-direction tests, mutation testing, cross-platform pitfalls, lessons learned |
| [quality/readme-demo-capture](quality/readme-demo-capture/SKILL.md) | Real README screenshots and a captioned demo video from headless Chrome, regenerable by script, embedded so it plays on GitHub |
| [quality/agent-evaluation-harness](quality/agent-evaluation-harness/SKILL.md) | Evidence that an LLM fix-it agent works: planted faults, independent verifier, independent critic, negative control, no-credentials replay, honest denominators and cost |

### Scripts

| Script | Purpose |
| --- | --- |
| `devops/secure-repository-migration/scripts/verify-clean-history.sh` | Verify a ref is safe to publish (shared history, emails, env files, patterns, gitleaks) |
| `devops/secure-repository-migration/scripts/pre-push-guard.sh` | `pre-push` hook limiting what may reach a remote; rules from git config |
| `devops/development-environment/scripts/init-env.sh` | Create `.env` from a template with generated or injected secrets, never printed |
| `devops/ci-pipeline/scripts/resolve-action-pin.sh` | Newest GitHub Action release older than N days, as a SHA-pinned `uses:` line |
| `migration/foundry-osdk-to-standalone/scripts/scan-foundry-artifacts.sh` | Inventory Foundry/OSDK artifacts with masked identifiers; `--check` gate after migration |
| `frontend/chic-app-style/scripts/generate_tokens.py` | Generate `tokens.css` from an OKLCH design spec with enforced WCAG contrast |
| `quality/automation-script-testing/assets/test-harness.sh` | `expect_exit` / `expect_output` helpers used by `tests/run-tests.sh` |

Scripts are Bash and run on Linux, macOS, and Git Bash on Windows. Each has `--help` or
usage notes in its header.

## Install

Claude Code reads skills from `~/.claude/skills/` (personal) or `.claude/skills/` in a
project. Copy or link the skill folders you want:

```sh
git clone https://github.com/jingzhanAI/ai-engineering-skills.git
mkdir -p ~/.claude/skills
cp -r ai-engineering-skills/devops/secure-repository-migration ~/.claude/skills/
# or, for one project:
mkdir -p .claude/skills && cp -r ai-engineering-skills/devops/ci-pipeline .claude/skills/
```

Each skill folder is self-contained, so the category folders (`devops/`, `backend/`, ...)
are only for browsing this repository. Other agents: copy the folders into that agent's
skills directory (for Codex, `~/.codex/skills/`).

## Conventions

- `name` equals the folder name (lowercase, hyphens); `description` says what the skill
  does and when to use it, in one or two sentences.
- `SKILL.md` stays short: outcome, workflow, real constraints, links. Details live in
  `references/`; reusable code in `scripts/`; files copied into output in `assets/`.
- Scripts are deterministic, print no secret values, and return non-zero on failure.
  Every script here has been run against a real project, including failure cases.
- Skills never authorize external actions on their own (pushes, deletions, visibility
  changes); they tell the agent to ask.
- No real credentials, personal data, or organization identifiers; examples use
  `example.com` and placeholders.

## Validate and test

```sh
python tools/validate_skills.py              # structure, links, script syntax, privacy
bash tests/run-tests.sh                      # 60 offline tests of every script and tool
RUN_NETWORK_TESTS=1 bash tests/run-tests.sh  # + GitHub API test for resolve-action-pin
```

The validator checks frontmatter, names, description length, relative links, script
syntax, placeholders, and that no real emails or platform identifiers slipped in. The test
suite builds synthetic fixtures (git repositories, app trees, env templates) and checks
every script in both directions: correct input passes, defective input fails. It was
mutation-tested: deliberately breaking any guarded rule makes the matching test fail.
CI runs both on every push and pull request (`.github/workflows/validate.yml`).

## Provenance

| Content | Origin |
| --- | --- |
| All skills, references, scripts, tests, and tools | Written for this repository with an AI coding assistant (Claude), from the author's own engineering work: migrating a hotel operations app to a standalone stack. Generalized; no project code, credentials, organization identifiers, or personal data are included. |
| `backend/rules-first-ai-ranking`, `backend/reviewable-change-workflow`, `quality/readme-demo-capture`, `quality/agent-evaluation-harness`, and the single-container and app-rule-mutation references | Written with an AI coding assistant (Claude) from the author's second project, a small staffing console (FastAPI, SQLite, an LLM ranking step), including its tests, mutation checks, and demo recording. `agent-evaluation-harness` is generalized from reading the evaluation code of the author's SAS agentic project (planted faults, critic, negative control, replay) and ships a runnable toy template; the SAS project was not re-run. Generalized; no project data or credentials are included. Code samples in the references were executed during authoring. |
| `migration/foundry-osdk-to-standalone` | Describes the publicly documented structure of OSDK React apps (the `@osdk/create-app` template is Apache-2.0, palantir/osdk-ts) and the author's migration method. Product names are used only to identify the source platform. Contains no Foundry code. |
| `frontend/chic-app-style` | The style name was inspired by a Foundry example. The author's own design direction was developed with ChatGPT; that text is not reproduced here. The principles and component guidance in this folder were written independently in this repository. `assets/tokens.css` is **generated** by `scripts/generate_tokens.py` from an OKLCH design spec defined in that script (target lightness, chroma, and hue per role, WCAG contrast targets, a 1.25 modular type scale, a 4px spacing grid). An earlier draft copied token values from a platform-generated stylesheet; it was replaced before publication, and no color, font, or layout value from that stylesheet remains beyond generic conventions (4px grid, `1rem` base, common radii). |
| Third-party tools referenced | gitleaks, GitHub Actions, Dev Container features, and Docker images are referenced by name and version, not redistributed. |

No license has been chosen yet; until one is added, all rights are reserved by the author.

## Adding a skill

1. Pick a category folder and a short, action-oriented name.
2. Write `SKILL.md` with frontmatter, then add references/scripts only where they change
   what the agent does.
3. Test scripts on a real case and a failing case.
4. Run the validator, add the skill to the catalog above.
