---
name: secure-repository-migration
description: Publish code from a private, vendor-hosted, or credential-laden repository to a new (often public) repository without carrying over sensitive history, identifiers, credentials, or personal metadata. Use when exporting a project out of a platform, open-sourcing internal code, or moving a repo whose history must not be published.
---

# Secure Repository Migration

Goal: the published repository contains only reviewed files, in a history that never
held anything sensitive, authored with a non-personal identity, and protected against
accidental pushes of the original history.

Deleting sensitive files in a new commit is not enough: every earlier commit still
contains them. Publish a history that never had them.

## Workflow

1. **Inventory the source.** Find credentials and identifiers in files, git config,
   remotes, and the credential store. Read
   [references/credential-management.md](references/credential-management.md).
2. **Clean the tree.** Remove platform configuration, secret-bearing files, and unused
   vendor template code; replace real values with an `.env.example`. Commit on a working
   branch (this history stays local).
3. **Review exactly what will be published.** Export `git ls-files -co --exclude-standard`
   and scan that set, not the working directory. Read
   [references/pre-publication-review.md](references/pre-publication-review.md).
4. **Create an orphan branch** with one reviewed commit and a noreply identity set in
   *local* git config. Read [references/orphan-branch.md](references/orphan-branch.md).
5. **Isolate and guard history**: dedicated remote, fixed push refspec, no tags, and a
   `pre-push` guard. Read
   [references/git-history-isolation.md](references/git-history-isolation.md).
6. **Verify** with `scripts/verify-clean-history.sh`, then dry-run the push.
7. **Publish only with explicit approval**, then enable branch protection and confirm CI.

## Scripts

- `scripts/verify-clean-history.sh` — checks a ref: orphan/root commits, no shared
  history with forbidden refs, commit emails, forbidden content patterns in every
  commit, committed env files, optional gitleaks. Exit code 0 only if all checks pass.
  Run `scripts/verify-clean-history.sh --help`.
- `scripts/pre-push-guard.sh` — install as `.git/hooks/pre-push`; rules come from
  `git config publish.<remote>.*` (see git-history-isolation.md).

## Non-negotiables

- Never `git push --all`, `--tags`, `--mirror`, `--force`, or `--no-verify` from the
  original clone to the new remote.
- Never print secret values while auditing; report file, commit, and rule instead.
- Do not delete or rewrite the original branches unless the user asks; keep them local.
- Licensing and ownership of exported or generated code are the user's decision; flag
  unknown provenance instead of adding a license.
- Treat each push, visibility change, or repository deletion as a separate approval.
