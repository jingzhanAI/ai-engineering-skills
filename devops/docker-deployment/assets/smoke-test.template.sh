#!/usr/bin/env bash
# Template: end-to-end smoke test against a running stack, through the same entry
# point a browser uses. Copy to scripts/smoke-test.sh and adapt the CHECKS section.
#
#   DEMO_PASSWORD=... APP_URL=http://localhost:8080 bash scripts/smoke-test.sh
#
# Exits non-zero if any check fails. Verify it once with a wrong password: it must fail.
set -uo pipefail

APP_URL="${APP_URL:-http://localhost:8080}"
API="$APP_URL/api"
: "${DEMO_PASSWORD:?Set DEMO_PASSWORD to the demo account password}"

jar_dir="$(mktemp -d)"
trap 'rm -rf "$jar_dir"' EXIT
failures=0

# expect <description> <expected HTTP status> <curl args...>
expect() {
  local name="$1" want="$2"
  shift 2
  local got
  got="$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 15 "$@")"
  if [[ "$got" == "$want" ]]; then
    echo "PASS  $name ($got)"
  else
    echo "FAIL  $name: expected $want, got $got"
    failures=$((failures + 1))
  fi
}

# sign_in <username>: stores the session cookie in a per-user cookie jar.
sign_in() {
  expect "$1 signs in" 200 --cookie-jar "$jar_dir/$1" \
    -X POST -H "Content-Type: application/json" \
    --data "{\"username\":\"$1\",\"password\":\"$DEMO_PASSWORD\"}" "$API/auth/login"
}

# ---- CHECKS: adapt to the application -------------------------------------
expect "web app is served" 200 "$APP_URL/"
expect "deep links fall back to the app" 200 "$APP_URL/some/deep/link"
expect "health is public" 200 "$API/health"
expect "data requires sign-in" 401 "$API/<protected-resource>"
expect "wrong password is rejected" 401 -X POST -H "Content-Type: application/json" \
  --data '{"username":"<user>","password":"definitely-wrong"}' "$API/auth/login"

sign_in "<privileged-user>"
expect "privileged user reads protected data" 200 --cookie "$jar_dir/<privileged-user>" "$API/<protected-resource>"

sign_in "<restricted-user>"
expect "restricted user is denied" 403 --cookie "$jar_dir/<restricted-user>" "$API/<restricted-resource>"
# ---------------------------------------------------------------------------

if ((failures > 0)); then
  echo "$failures check(s) failed."
  exit 1
fi
echo "All checks passed."
