#!/usr/bin/env bash
# Verify that a git ref is safe to publish. Prints findings without secret values.
#
# Usage:
#   verify-clean-history.sh --ref <ref> [options]
#
# Options:
#   --ref REF                 ref to verify (required), e.g. a publish branch
#   --expect-single-commit    require exactly one commit (a fresh orphan branch)
#   --forbid-ref REF          ref whose history must not be shared (repeatable)
#   --email-regex RE          every author/committer email must match RE
#   --pattern RE              forbidden content regex, checked in every commit (repeatable)
#   --patterns-file FILE      file with one forbidden regex per line (# comments allowed)
#   --gitleaks                also run gitleaks (local binary, else Docker image)
#   -h, --help                show this help
#
# Exit status: 0 if every check passes, 1 if any check fails, 2 on usage errors.
set -uo pipefail

usage() { sed -n '2,/^set -uo/{/^set -uo/d;s/^# \{0,1\}//;p}' "$0"; }

ref="" single=0 email_re="" gitleaks=0
forbid=() patterns=()
while (($#)); do
  case "$1" in
    --ref) ref="${2:?}"; shift 2 ;;
    --expect-single-commit) single=1; shift ;;
    --forbid-ref) forbid+=("${2:?}"); shift 2 ;;
    --email-regex) email_re="${2:?}"; shift 2 ;;
    --pattern) patterns+=("${2:?}"); shift 2 ;;
    --patterns-file)
      while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == \#* ]] || patterns+=("$line")
      done <"${2:?}"
      shift 2 ;;
    --gitleaks) gitleaks=1; shift ;;
    -h | --help) usage; exit 0 ;;
    *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
done
[[ -n "$ref" ]] || { echo "--ref is required (see --help)" >&2; exit 2; }
git rev-parse -q --verify "$ref^{commit}" >/dev/null || { echo "not a commit: $ref" >&2; exit 2; }

failures=0
pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; failures=$((failures + 1)); }
info() { printf 'INFO  %s\n' "$*"; }

commits="$(git rev-list "$ref")"
count="$(printf '%s\n' "$commits" | grep -c .)"
roots="$(git rev-list --max-parents=0 "$ref" | grep -c .)"
info "$ref: $count commit(s), $roots root commit(s)"

# 1. Shape
if ((single)); then
  ((count == 1)) && pass "exactly one commit" || fail "expected 1 commit, found $count"
fi

# 2. No shared history with forbidden refs
for f in "${forbid[@]+"${forbid[@]}"}"; do
  if ! git rev-parse -q --verify "$f^{commit}" >/dev/null; then
    info "forbidden ref not found locally, skipped: $f"
  elif git merge-base "$ref" "$f" >/dev/null 2>&1; then
    fail "shares history with $f"
  else
    pass "no shared history with $f"
  fi
done

# 3. Commit identity (emails are counted, not printed)
if [[ -n "$email_re" ]]; then
  bad="$(git log --format='%ae%n%ce' "$ref" | sort -u | grep -Evc -- "$email_re")"
  ((bad == 0)) && pass "all author/committer emails match /$email_re/" ||
    fail "$bad distinct author/committer email(s) do not match /$email_re/"
fi

# 4. Committed env files anywhere in history
env_files="$(git log --format= --name-only "$ref" | sort -u | grep -E '(^|/)\.env($|\.)' | grep -vE '(^|/)\.env\.example$' || true)"
[[ -z "$env_files" ]] && pass "no .env files in any commit" ||
  fail "env file(s) in history: $(printf '%s ' $env_files)"

# 5. Forbidden content in every commit (reports commit:file, never the match)
for p in "${patterns[@]+"${patterns[@]}"}"; do
  hits="$(printf '%s\n' "$commits" | xargs git grep -I -l -i -E -e "$p" 2>/dev/null | sort -u || true)"
  if [[ -z "$hits" ]]; then
    pass "pattern not found in any commit: /$p/"
  else
    n="$(printf '%s\n' "$hits" | grep -c .)"
    fail "pattern /$p/ found in $n commit:file location(s), e.g. $(printf '%s\n' "$hits" | head -3 | sed -E 's/^([0-9a-f]{8})[0-9a-f]*:/\1:/' | tr '\n' ' ')"
  fi
done

# 6. Optional gitleaks over the ref's history
if ((gitleaks)); then
  top="$(git rev-parse --show-toplevel)"
  if command -v gitleaks >/dev/null 2>&1; then
    gitleaks git "$top" --log-opts="$ref" --redact --no-banner >/dev/null 2>&1
    rc=$?
  elif command -v docker >/dev/null 2>&1; then
    MSYS_NO_PATHCONV=1 docker run --rm -v "$top:/repo:ro" \
      -e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0='*' \
      ghcr.io/gitleaks/gitleaks:v8.30.1 git /repo --log-opts="$ref" --redact --no-banner >/dev/null 2>&1
    rc=$?
  else
    rc=127
  fi
  case "$rc" in
    0) pass "gitleaks: no leaks in $ref" ;;
    1) fail "gitleaks reported leaks (rerun gitleaks with --verbose --redact to see where)" ;;
    *) fail "gitleaks did not run (exit $rc); install gitleaks or Docker" ;;
  esac
fi

echo
if ((failures)); then
  echo "RESULT: $failures check(s) failed for $ref"
  exit 1
fi
echo "RESULT: all checks passed for $ref"
