# Orphan branch: one clean initial commit

An orphan branch has no parent commit, so it shares no objects' history with any other
branch. Its single commit contains exactly the files you staged.

## Identity first (repository-local)

```sh
# GitHub: Settings → Emails → "Keep my email addresses private" shows this address.
git config --local user.email "<id>+<username>@users.noreply.github.com"
git config --local user.name  "<display name or username>"
```

Use `--local` so other repositories keep their identity. Also enable GitHub's
"Block command line pushes that expose my email".

## Create the commit

```sh
# Keeps the current index and working tree (the reviewed files) staged.
git checkout --orphan <publish-branch>

# Stage exactly the reviewed set; exclude personal edits explicitly.
git add -A -- . ':!.vscode/settings.json'
git status --short            # review: nothing unexpected, nothing missing

git commit -m "Initial commit: <project>"
```

`git switch --orphan` differs: it starts from an *empty* tree. Use it when you want to
copy files in deliberately instead.

## Verify

```sh
git rev-list --count <publish-branch>       # 1
git log -1 --format='%P' <publish-branch>   # empty → no parent
git log -1 --format='%ae %ce' <publish-branch>
git merge-base <publish-branch> <original>  # no output, exit 1 → no shared history
git ls-files -o --exclude-standard          # empty → nothing left out by accident
```

Or run `scripts/verify-clean-history.sh --ref <publish-branch> --expect-single-commit ...`.

## Later commits

Commit normally on the publish branch; the local identity persists. Never merge or
cherry-pick from the original branches (a merge would import their whole history).
To bring over a later fix from the original code, re-apply it as a fresh change.

## Pitfalls

| Pitfall | Effect | Avoid by |
| --- | --- | --- |
| `git add -A` with personal edits present | Local settings published | Pathspec exclusions; review `git diff --cached --stat` |
| Global email still institutional | Old identity on new commits | `--local` noreply identity before committing |
| Merging the original branch later | Entire old history published | Guard hook with `forbiddenRef`; re-apply changes instead |
| Annotated tags created on old commits | Old commits pushed with `--tags` | `tagOpt --no-tags`; guard rejects `refs/tags/*` |
