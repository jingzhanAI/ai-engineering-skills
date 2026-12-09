#!/usr/bin/env bash
# Find the newest release tag of a GitHub Action that is at least N days old and
# print a SHA-pinned `uses:` line for it.
#
# Usage:
#   resolve-action-pin.sh <owner/repo> [min-age-days] [major]
#
#   min-age-days  skip releases newer than this (default 14)
#   major         only consider tags vX.* with this major, e.g. 7
#
# Example:
#   resolve-action-pin.sh actions/checkout 14
#   -> uses: actions/checkout@<40-char-sha> # v7.0.1 (2026-07-17, 145 days old)
#
# Needs git, curl, and either python3 or python. Uses the unauthenticated GitHub API
# (60 requests/hour); set GITHUB_TOKEN to raise the limit.
set -euo pipefail

if [[ $# -lt 1 || "$1" == -h || "$1" == --help ]]; then
  sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "$0"
  [[ $# -lt 1 ]] && exit 2 || exit 0
fi
repo="$1"
min_age="${2:-14}"
major="${3:-}"
py=""
for candidate in python3 python; do
  # Must actually run: on Windows, python3 can be a non-working Store alias.
  if command -v "$candidate" >/dev/null 2>&1 && "$candidate" -c 'pass' >/dev/null 2>&1; then
    py="$candidate"
    break
  fi
done
[[ -n "$py" ]] || { echo "a working python3 or python is required" >&2; exit 2; }

auth=()
[[ -n "${GITHUB_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")

# All semver tags, newest first. Annotated tags appear twice; the ^{} line is the commit.
refs="$(git ls-remote --tags "https://github.com/$repo")"
tags="$(printf '%s\n' "$refs" | awk '{print $2}' | sed -n 's#^refs/tags/\(v[0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' |
  { if [[ -n "$major" ]]; then grep "^v$major\."; else cat; fi; } | sort -rV)"
[[ -n "$tags" ]] || { echo "no vX.Y.Z tags found for $repo" >&2; exit 1; }

now="$(date -u +%s)"
for tag in $tags; do
  sha="$(printf '%s\n' "$refs" | awk -v r="refs/tags/$tag^{}" '$2==r {print $1}')"
  [[ -n "$sha" ]] || sha="$(printf '%s\n' "$refs" | awk -v r="refs/tags/$tag" '$2==r {print $1}')"
  date="$(curl -fsS "${auth[@]+"${auth[@]}"}" -H 'User-Agent: resolve-action-pin' \
    "https://api.github.com/repos/$repo/commits/$sha" |
    "$py" -c 'import json,sys; print(json.load(sys.stdin)["commit"]["committer"]["date"])')"
  ts="$("$py" -c 'import sys,datetime; print(int(datetime.datetime.fromisoformat(sys.argv[1].replace("Z","+00:00")).timestamp()))' "$date")"
  age=$(((now - ts) / 86400))
  if ((age >= min_age)); then
    echo "uses: $repo@$sha # $tag (${date%%T*}, $age days old)"
    exit 0
  fi
  echo "skip $tag: only $age days old (< $min_age)" >&2
done
echo "no release of $repo is at least $min_age days old" >&2
exit 1
