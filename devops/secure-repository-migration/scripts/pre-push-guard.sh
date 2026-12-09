#!/usr/bin/env bash
# Git pre-push hook: guard what may be published to a specific remote.
#
# Install:  cp scripts/git-hooks/pre-push-guard.sh .git/hooks/pre-push
#
# Rules are read from local git config, so the script contains no project data.
# A remote without a `publish.<remote>.source` entry is not checked.
#
#   git config publish.<remote>.source        <local branch allowed to be pushed>
#   git config publish.<remote>.target        <remote branch it may update>
#   git config publish.<remote>.emailPattern  <regex every author/committer email must match>
#   git config --add publish.<remote>.forbiddenRef <ref whose history must never be pushed>
#
# Rejects: other branches, tags, deletions, any commit sharing history with a
# forbidden ref, and commits whose author/committer email does not match.
# (`git push --no-verify` skips hooks; do not use it for guarded remotes.)
set -uo pipefail

remote="$1"
source_branch="$(git config --get "publish.$remote.source")" || exit 0
target_branch="$(git config --get "publish.$remote.target")" || {
  echo "pre-push guard: publish.$remote.target is not set" >&2
  exit 1
}
email_pattern="$(git config --get "publish.$remote.emailPattern" || true)"
mapfile -t forbidden_refs < <(git config --get-all "publish.$remote.forbiddenRef" || true)

zero="0000000000000000000000000000000000000000"
fail() {
  echo "pre-push guard ($remote): REJECTED: $*" >&2
  exit 1
}

pushed=0
while read -r local_ref local_sha remote_ref remote_sha; do
  pushed=$((pushed + 1))
  [[ "$local_sha" == "$zero" ]] && fail "deleting $remote_ref is not allowed"
  [[ "$local_ref" == "refs/heads/$source_branch" ]] ||
    fail "only refs/heads/$source_branch may be pushed (attempted $local_ref)"
  [[ "$remote_ref" == "refs/heads/$target_branch" ]] ||
    fail "only refs/heads/$target_branch may be updated (attempted $remote_ref)"

  for ref in "${forbidden_refs[@]}"; do
    [[ -z "$ref" ]] && continue
    git rev-parse -q --verify "$ref^{commit}" >/dev/null || continue
    if git merge-base "$local_sha" "$ref" >/dev/null 2>&1; then
      fail "$local_ref shares history with forbidden ref $ref"
    fi
  done

  if [[ -n "$email_pattern" ]]; then
    range="$local_sha"
    [[ "$remote_sha" != "$zero" ]] && range="$remote_sha..$local_sha"
    bad="$(git log --format='%ae%n%ce' "$range" | sort -u | grep -Ev "$email_pattern" || true)"
    [[ -n "$bad" ]] && fail "commits contain an email that does not match publish.$remote.emailPattern"
  fi
done

echo "pre-push guard ($remote): $pushed ref update(s) checked: OK" >&2
exit 0
