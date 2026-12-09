# Credential management during a repository migration

## Where credentials hide

| Location | Example | Inspect without revealing |
| --- | --- | --- |
| Remote URLs | `https://user:TOKEN@host/repo.git` in `.git/config` | `git remote -v \| sed -E 's#://[^@/]+@#://***@#'` |
| Package manager config | `.npmrc` `_authToken=`, `pip.conf`, `.pypirc` | grep for `authToken`, `password` and show file names only |
| Env files | `.env`, `.env.production`, `.env.local` | `git ls-files \| grep -E '(^\|/)\.env'` |
| CI config | inline tokens, registry URLs | review CI files by hand |
| OS credential store | Git Credential Manager entries | Windows: `cmdkey /list` (names only); macOS: Keychain Access |
| Shell / user env | `*_TOKEN` variables | check presence, never print values |
| Git history | secrets removed later but still in old commits | gitleaks `git` over all refs |

## Inspect a token safely

Classify a token (type, expiry) without printing it: extract it into a variable,
decode only the JWT payload claims you need (`exp`, `iat`, claim *names*), and unset
the variable. Never echo the token, its signature, or full claims that identify people.

To prove a token was removed everywhere: keep a short tail of it in memory, search
`.git` and other candidate files for that substring, report file names only.

## Revoke, then remove

1. **Revoke at the issuer** (account settings → tokens, or an administrator). Revocation
   is what makes a leaked copy harmless; deleting local copies is not enough.
2. **Remove local copies**: `git remote remove <name>` or `git remote set-url` to a
   credential-free URL; delete stale OS credential entries
   (`cmdkey /delete:git:https://<host>`); unset env vars.
3. **Short-lived tokens** (for example 7-day clone tokens) still deserve removal; note
   the expiry in the migration log.

## Replace with configuration

- Commit only `.env.example` with **empty** secret values and comments on how to
  generate them.
- Applications validate required secrets at startup and refuse to run without them;
  Compose uses `${VAR:?message}`.
- Generate secrets per environment (`openssl rand -hex 32`); prefer platform secret
  stores (Codespaces/Actions secrets, cloud secret managers).
- CI: generate throwaway secrets per run instead of storing them.

## If a secret was already published

1. Revoke/rotate it immediately (assume it is compromised).
2. Then clean up: make the repository private if possible, publish a fresh isolated
   history, and contact the host's support to purge cached views if required.
3. Note what leaked, when, and the rotation in the migration log.
