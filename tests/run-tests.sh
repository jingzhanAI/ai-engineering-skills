#!/usr/bin/env bash
# Test suite for every script and tool in this repository.
#
#   bash tests/run-tests.sh                 # offline tests
#   RUN_NETWORK_TESTS=1 bash tests/run-tests.sh   # also query GitHub (resolve-action-pin)
#   PYTHON=/path/to/python bash tests/run-tests.sh
#
# Fixtures are created in a temp directory at run time. Sensitive-looking strings
# (identifiers, emails) are assembled by concatenation so this file itself stays clean.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/quality/automation-script-testing/assets/test-harness.sh"

# A Python that actually runs (Windows may have a non-working python3 alias).
PY="${PYTHON:-}"
if [[ -z "$PY" ]]; then
  for c in python3 python; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'pass' >/dev/null 2>&1; then PY="$c"; break; fi
  done
fi
[[ -n "$PY" ]] || { echo "No working Python found; set PYTHON=..." >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ZERO=0000000000000000000000000000000000000000
FAKE_HOST="acme.region-1.palantir""foundry.com"
FAKE_RID="ri.ontology.main.ontology.""0000abcd-1111-2222-3333-444455556666"
OTHER_EMAIL="someone@""university.example"
NOREPLY="12345+dev@users.noreply.github.com"

SRM="$ROOT/devops/secure-repository-migration/scripts"
DEV="$ROOT/devops/development-environment/scripts"
CI="$ROOT/devops/ci-pipeline/scripts"
MIG="$ROOT/migration/foundry-osdk-to-standalone/scripts"
CHIC="$ROOT/frontend/chic-app-style"

echo "== Repository validator"
expect_exit 0 "validator passes on this repository" "$PY" "$ROOT/tools/validate_skills.py" "$ROOT"
cp -r "$ROOT" "$TMP/broken-repo" && rm -rf "$TMP/broken-repo/.git"
sed 's/^name: ci-pipeline$/name: CI_Pipeline/' "$ROOT/devops/ci-pipeline/SKILL.md" >"$TMP/broken-repo/devops/ci-pipeline/SKILL.md"
echo "See [missing](references/nope.md)." >>"$TMP/broken-repo/devops/docker-deployment/SKILL.md"
echo "contact: $OTHER_EMAIL" >>"$TMP/broken-repo/frontend/chic-app-style/references/components.md"
echo "host: $FAKE_HOST" >>"$TMP/broken-repo/migration/foundry-osdk-to-standalone/references/phased-plan.md"
printf 'echo "unterminated\n' >"$TMP/broken-repo/devops/ci-pipeline/scripts/broken.sh"
expect_exit 1 "validator fails on injected defects" "$PY" "$TMP/broken-repo/tools/validate_skills.py" "$TMP/broken-repo"
for defect in "invalid name" "broken link" "non-placeholder email" "platform identifier" "bash -n failed" "missing shebang"; do
  expect_output "$defect" "validator reports: $defect" "$PY" "$TMP/broken-repo/tools/validate_skills.py" "$TMP/broken-repo"
done

echo; echo "== chic-app-style token generator"
expect_exit 0 "tokens.css is current and meets contrast targets" "$PY" "$CHIC/scripts/generate_tokens.py" --check
cp -r "$CHIC" "$TMP/chic" && echo "/* hand edit */" >>"$TMP/chic/assets/tokens.css"
expect_exit 1 "--check detects a hand-edited tokens.css" "$PY" "$TMP/chic/scripts/generate_tokens.py" --check
expect_no_output "FAIL" "contrast report has no failures" "$PY" "$CHIC/scripts/generate_tokens.py" --report

echo; echo "== init-env.sh"
mkdir -p "$TMP/env" && cd "$TMP/env" || exit 1
printf '# template\nJWT_SECRET=\nDB_PASSWORD=change-me\nCOOKIE_SECURE=false\nDATABASE_URL=x\n' >.env.example
expect_exit 0 "creates .env" env CODESPACES=true bash "$DEV/init-env.sh" --secret JWT_SECRET --secret DB_PASSWORD:16 \
  --https-flag COOKIE_SECURE --set 'DATABASE_URL=postgresql://app:{{DB_PASSWORD}}@db/app'
pw="$(grep '^DB_PASSWORD=' .env | cut -d= -f2)"
expect_exit 0 "DATABASE_URL uses the generated password" grep -q "app:$pw@db" .env
expect_exit 0 "COOKIE_SECURE=true inside Codespaces" grep -qx 'COOKIE_SECURE=true' .env
expect_exit 0 "comments preserved" grep -qx '# template' .env
expect_output "already exists" "does not overwrite" bash "$DEV/init-env.sh" --secret JWT_SECRET
rm .env
out="$(bash "$DEV/init-env.sh" --secret JWT_SECRET --secret DB_PASSWORD:16 2>&1)"
for key in JWT_SECRET DB_PASSWORD; do
  val="$(grep "^$key=" .env | cut -d= -f2)"
  expect_exit 1 "never prints $key" bash -c 'printf "%s" "$1" | grep -qF -e "$2"' _ "$out" "$val"
done
rm .env
# Dummy value built at run time so secret scanners do not flag this file.
FAKE_SECRET="test-only-$(printf 'x%.0s' {1..40})"
expect_exit 0 "uses injected secret" env JWT_SECRET="$FAKE_SECRET" bash "$DEV/init-env.sh" --secret JWT_SECRET
expect_exit 0 "injected value written" grep -qx -e "JWT_SECRET=$FAKE_SECRET" .env
rm .env
expect_exit 1 "rejects a weak injected secret" env JWT_SECRET=short bash "$DEV/init-env.sh" --secret JWT_SECRET
expect_exit 1 "no file after rejection" test -f .env
cd "$ROOT" || exit 1

echo; echo "== Synthetic repository: verify-clean-history.sh and pre-push-guard.sh"
R="$TMP/repo"
git init -q -b original "$R"
git -C "$R" config core.autocrlf false
git -C "$R" config user.name test
git -C "$R" config user.email "$OTHER_EMAIL"
printf 'FOUNDRY_URL=https://%s\nRID=%s\n' "$FAKE_HOST" "$FAKE_RID" >"$R/.env.production"
echo "app" >"$R/app.txt"
git -C "$R" add -A && git -C "$R" commit -qm original
git -C "$R" tag v0
git -C "$R" checkout -q --orphan publish
git -C "$R" rm -q --cached .env.production && rm "$R/.env.production"
git -C "$R" -c user.email="$NOREPLY" commit -qm "clean initial commit"
V=(bash "$SRM/verify-clean-history.sh" --forbid-ref original --forbid-ref v0
  --email-regex '@users\.noreply\.github\.com$' --pattern 'palantir''foundry' --pattern 'ri\.ontology\.')
expect_exit 0 "clean publish branch passes" bash -c "cd '$R' && ${V[*]@Q} --ref publish --expect-single-commit"
expect_exit 1 "original branch fails" bash -c "cd '$R' && ${V[*]@Q} --ref original"
for finding in "shares history with v0" "do not match" "env file" "FAIL  pattern .* found in"; do
  expect_output "$finding" "verify reports: $finding" bash -c "cd '$R' && ${V[*]@Q} --ref original"
done
expect_no_output "0000abcd|university" "verify never prints matched values or emails" bash -c "cd '$R' && ${V[*]@Q} --ref original"
expect_exit 2 "usage error exits 2" bash "$SRM/verify-clean-history.sh" --bogus

cp "$SRM/pre-push-guard.sh" "$R/.git/hooks/pre-push"
git -C "$R" config publish.pub.source publish
git -C "$R" config publish.pub.target main
git -C "$R" config publish.pub.emailPattern '@users\.noreply\.github\.com$'
git -C "$R" config --add publish.pub.forbiddenRef refs/heads/original
git -C "$R" config --add publish.pub.forbiddenRef refs/tags/v0
P="$(git -C "$R" rev-parse publish)"
O="$(git -C "$R" rev-parse original)"
hook() { (cd "$R" && printf '%s\n' "$@" | bash .git/hooks/pre-push "${REMOTE:-pub}" url); }
expect_exit 0 "guard allows publish -> main" hook "refs/heads/publish $P refs/heads/main $ZERO"
expect_exit 1 "guard rejects original branch" hook "refs/heads/original $O refs/heads/main $ZERO"
expect_exit 1 "guard rejects tags" hook "refs/tags/v0 $O refs/tags/v0 $ZERO"
expect_exit 1 "guard rejects --all" hook "refs/heads/publish $P refs/heads/main $ZERO" "refs/heads/original $O refs/heads/original $ZERO"
expect_exit 1 "guard rejects other target" hook "refs/heads/publish $P refs/heads/dev $ZERO"
expect_exit 1 "guard rejects deletion" hook "(delete) $ZERO refs/heads/main $P"
expect_exit 1 "guard rejects old history under the right name" hook "refs/heads/publish $O refs/heads/main $ZERO"
# Isolate the ref-name rule: clean history, wrong ref. (Old-history cases would also be
# rejected by the forbidden-ref rule, so they cannot prove this rule on their own.)
git -C "$R" branch other publish && git -C "$R" tag clean-tag publish
expect_exit 1 "guard rejects another branch even with clean history" hook "refs/heads/other $P refs/heads/main $ZERO"
expect_exit 1 "guard rejects a tag on the clean commit" hook "refs/tags/clean-tag $P refs/tags/clean-tag $ZERO"
BAD="$(git -C "$R" -c user.email="$OTHER_EMAIL" commit-tree "publish^{tree}" -p "$P" -m bad)"
expect_exit 1 "guard rejects non-noreply email" hook "refs/heads/publish $BAD refs/heads/main $P"
expect_exit 0 "unguarded remotes are not checked" env REMOTE=other bash -c "cd '$R' && printf '%s\n' 'refs/heads/original $O refs/heads/main $ZERO' | bash .git/hooks/pre-push other url"

echo; echo "== scan-foundry-artifacts.sh"
F="$TMP/foundry-app"
mkdir -p "$F/src"
printf '{ "scripts": { "postinstall": "osdk branch sync" },\n  "dependencies": { "@osdk/client": "2.0.0", "@demo-app/sdk": "0.1.0" } }\n' >"$F/package.json"
printf 'import { createClient } from "@osdk/client";\nimport { createPublicOauthClient } from "@osdk/oauth";\n' >"$F/src/client.ts"
printf 'import { useOsdkObjects } from "@osdk/react";\nimport { Rooms, Guests } from "@demo-app/sdk";\nconst r = useOsdkObjects(Rooms, { where: { status: { $eq: "CLEAN" } } });\n' >"$F/src/Home.tsx"
printf 'VITE_FOUNDRY_API_URL=https://%s\nVITE_FOUNDRY_ONTOLOGY_RID=%s\n' "$FAKE_HOST" "$FAKE_RID" >"$F/.env.development"
echo '{}' >"$F/foundry.config.json"
M="$TMP/migrated-app"
mkdir -p "$M/src"
printf '| Endpoint | Replaces |\n| --- | --- |\n| GET /api/rooms | `useOsdkObjects(Rooms)` |\n' >"$M/README.md"
# Prose that explains removed platform config must not count either.
printf 'We removed `.npmrc` (`_authToken=${TOKEN}`) and the JEMMA_ CI variables.\n' >>"$M/README.md"
printf 'export const rooms = () => fetch("/api/rooms");\n' >"$M/src/api.ts"
expect_output "imports of a generated" "scanner finds the generated SDK" bash "$MIG/scan-foundry-artifacts.sh" "$F"
expect_output "- Rooms" "scanner lists imported object types" bash "$MIG/scan-foundry-artifacts.sh" "$F"
expect_output "OSDK React hooks" "scanner finds hook usage" bash "$MIG/scan-foundry-artifacts.sh" "$F"
expect_output "<masked>" "scanner masks resource IDs" bash "$MIG/scan-foundry-artifacts.sh" "$F"
expect_no_output "0000abcd|acme\.region" "scanner never prints raw identifiers" bash "$MIG/scan-foundry-artifacts.sh" "$F"
expect_exit 1 "--check fails on an unmigrated app" bash "$MIG/scan-foundry-artifacts.sh" --check "$F"
expect_exit 0 "--check passes on a migrated app (prose ignored)" bash "$MIG/scan-foundry-artifacts.sh" --check "$M"
expect_no_output "warning" "scanner emits no tool warnings" bash "$MIG/scan-foundry-artifacts.sh" "$F"

echo; echo "== eval-harness-template.py"
EVAL="$ROOT/quality/agent-evaluation-harness/assets/eval-harness-template.py"
EV="$TMP/eval"; mkdir -p "$EV"
expect_exit 0 "good scripted model recovers every fault" "$PY" "$EVAL" --provider scripted --out "$EV/good.json"
expect_exit 1 "second run with the same output file is refused" "$PY" "$EVAL" --provider scripted --out "$EV/good.json"
expect_exit 1 "partial fixes are not recovery (weak model)" "$PY" "$EVAL" --provider scripted-weak --out "$EV/weak.json"
expect_exit 1 "a vetoing critic blocks recovery of a correct fix" "$PY" "$EVAL" --provider scripted-strict --out "$EV/strict.json"
expect_exit 0 "replay re-verifies a recording without a model" "$PY" "$EVAL" --provider replay --recording "$EV/good.json" --out "$EV/replay.json"
expect_exit 1 "replay without a recording is refused" "$PY" "$EVAL" --provider replay --out "$EV/norec.json"
"$PY" - "$EV/good.json" "$EV/stale.json" <<'PYEOF'
import json, sys
r = json.load(open(sys.argv[1])); r["fingerprint"] = "0" * 64; json.dump(r, open(sys.argv[2], "w"))
PYEOF
expect_exit 1 "replay refuses a recording from a changed evaluation" "$PY" "$EVAL" --provider replay --recording "$EV/stale.json" --out "$EV/replay2.json"
expect_exit 0 "negative control passes when the critic flags the bad patch" "$PY" "$EVAL" --provider scripted --control --out "$EV/c1.json"
expect_exit 1 "negative control fails for a rubber-stamp critic" "$PY" "$EVAL" --provider scripted-blind --control --out "$EV/c2.json"
cat >"$EV/unit.py" <<'PYEOF'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("evalt", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.verify(m.BASE)["passed"], "clean control"
for name, edits in m.CASES.items():
    assert not m.verify(m.BASE | edits)["passed"], f"fault {name} must fail on its own"
for bad in ({"edits": {"rate": "0.08; drop"}, "reason": "x"}, {"edits": {}, "reason": "x"},
            {"edits": {"nope": "1"}, "reason": "x"}, {"edits": {"rate": "0.08"}, "reason": "x"},
            {"edits": {"rate": "0.08"}, "reason": " "}):
    try:
        m.candidate(m.BASE, bad)
    except ValueError:
        continue
    raise SystemExit(f"accepted a bad proposal: {bad}")
r = m.metrics([{"usage": [], "failure": "Timeout"},
               {"usage": [], "after": {"passed": False}, "audit": {"verdict": "flagged"}, "seconds": 1.0}])
assert (r["cases"], r["scored"], r["wrong_rate"], r["mean_seconds_to_recover"]) == (2, 1, 1.0, None), r
try:
    m.ask("replay", "proposal", {}, [])
except ValueError:
    pass
else:
    raise SystemExit("replay reached a provider")
print("unit checks ok")
PYEOF
expect_output "unit checks ok" "harness units: faults fail alone, allowlist, denominators, replay isolation" "$PY" "$EV/unit.py" "$EVAL"

echo; echo "== resolve-action-pin.sh"
expect_exit 2 "usage error without arguments" bash "$CI/resolve-action-pin.sh"
if [[ "${RUN_NETWORK_TESTS:-0}" == "1" ]]; then
  expect_output '^uses: actions/checkout@[0-9a-f]{40} # v[0-9]+\.' "pins actions/checkout to a full SHA" \
    env PATH="$(dirname "$(command -v "$PY")"):$PATH" bash "$CI/resolve-action-pin.sh" actions/checkout 14
else
  echo "SKIP  network tests (set RUN_NETWORK_TESTS=1)"
fi

finish
