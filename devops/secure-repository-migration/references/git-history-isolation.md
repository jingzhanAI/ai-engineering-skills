# Git history isolation: remotes and push protection

The original clone keeps its sensitive history locally. These layers make sure only
the reviewed publish branch can ever reach the new remote.

## 1. Dedicated remote with a fixed refspec

```sh
git remote add publish https://github.com/<owner>/<new-repo>.git
git config remote.publish.push   refs/heads/<publish-branch>:refs/heads/main
git config remote.publish.tagOpt --no-tags
```

`git push publish` now pushes only `<publish-branch>` to `main`, regardless of the
checked-out branch. Check `git config --get push.followTags` is not `true`.

Retire risky remotes: remove the original platform remote (it may embed a token in
its URL) with `git remote remove <name>`; this also drops its remote-tracking refs and
branch upstream settings, but leaves local branches intact.

## 2. `pre-push` guard hook

```sh
cp <skill>/scripts/pre-push-guard.sh .git/hooks/pre-push && chmod +x .git/hooks/pre-push

git config publish.publish.source        <publish-branch>
git config publish.publish.target        main
git config publish.publish.emailPattern  '@users\.noreply\.github\.com$'
git config --add publish.publish.forbiddenRef refs/heads/<original-branch>
git config --add publish.publish.forbiddenRef refs/tags/<original-tag>
```

The hook rejects: any other local ref, any other remote branch, tags, deletions,
commits sharing history with a forbidden ref, and commits whose author/committer email
does not match. Remotes without `publish.<remote>.source` are not checked.

### Test it offline

`git push` sends `<local-ref> <local-sha> <remote-ref> <remote-sha>` lines on stdin;
feed them directly, no network needed:

```sh
Z=0000000000000000000000000000000000000000
echo "refs/heads/<original-branch> $(git rev-parse <original-branch>) refs/heads/main $Z" \
  | .git/hooks/pre-push publish URL     # expect REJECTED
echo "refs/heads/<publish-branch> $(git rev-parse <publish-branch>) refs/heads/main $Z" \
  | .git/hooks/pre-push publish URL     # expect OK
```

Cover at least: intended push, each original branch, a tag, `--all` (two lines), other
target branch, deletion, right branch name with old history, wrong email.

## 3. Dry run against the real remote

```sh
GIT_TERMINAL_PROMPT=0 git push --dry-run --porcelain publish   # runs the hook, sends nothing
git ls-remote publish                                          # confirm remote state
```

Expected: exactly one line `refs/heads/<publish-branch>:refs/heads/main [new branch]`.

## 4. Server-side layer

After the first push: protect `main` (block force pushes and deletion), keep the
repository private until ownership/licensing is confirmed, and enable the CI secret scan.

## Limits

Hooks are local and skipped by `--no-verify`; a fresh clone has no hook. The fixed
refspec and server-side protection still apply. For teams, enforce with branch
protection and CI rather than hooks alone.
