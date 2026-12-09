#!/usr/bin/env bash
# Inventory Palantir Foundry / OSDK artifacts in a source tree. Identifiers are masked.
#
# Usage:
#   scan-foundry-artifacts.sh [--check] [DIR]
#
#   DIR       directory to scan (default: current directory)
#   --check   exit 1 if any artifact, SDK usage, or identifier remains (use after migration)
#
# Skips node_modules, .git, virtualenvs, and build output. Descriptive mentions of the
# words "Foundry" or "OSDK" in prose are not counted.
set -uo pipefail

check=0
[[ "${1:-}" == "--check" ]] && { check=1; shift; }
case "${1:-}" in -h | --help) sed -n '2,/^set -uo/{/^set -uo/d;s/^# \{0,1\}//;p}' "$0"; exit 0 ;; esac
dir="${1:-.}"
[[ -d "$dir" ]] || { echo "not a directory: $dir" >&2; exit 2; }
cd "$dir" || exit 2

prune=(-name node_modules -o -name .git -o -name .venv -o -name venv -o -name dist -o -name build -o -name __pycache__)
files() { find . \( "${prune[@]}" \) -prune -o -type f -print | sed 's#^\./##'; }
grep_tree() { # grep_tree <regex> : file:line for matches in text files
  files | while IFS= read -r f; do grep -I -n -E -e "$1" "$f" 2>/dev/null | sed "s#^#$f:#" | cut -d: -f1,2; done
}
code_re='\.(ts|tsx|js|jsx|mjs|cjs|vue|svelte|html)$|(^|/)\.env[^/]*$'
grep_code() { # grep_code <regex> : like grep_tree, but only code/config files (not prose)
  # ENVIRON avoids awk -v escape processing of the regex.
  grep_tree "$1" | CODE_RE="$code_re" awk -F: '$1 ~ ENVIRON["CODE_RE"]' || true
}
mask() { sed -E 's/(ri\.[a-z0-9-]+\.[a-z0-9-]+\.[a-z0-9-]+\.)[0-9a-f-]{8,}/\1<masked>/g; s/[a-z0-9-]+\.[a-z0-9-]+\.palantirfoundry\.com/<host>.palantirfoundry.com/g'; }

total=0
section() { printf '\n== %s\n' "$1"; }
report() { # report <label> <lines...>
  local label="$1" lines="$2" n
  n="$(printf '%s' "$lines" | grep -c . || true)"
  if ((n > 0)); then
    printf '  %-44s %3d\n' "$label" "$n"
    printf '%s\n' "$lines" | head -8 | sed 's/^/      /'
    ((n > 8)) && echo "      ..."
    total=$((total + n))
  fi
}

section "Platform configuration files"
report "Foundry hosting / CI / template metadata" \
  "$(files | grep -E '(^|/)(foundry\.config\.json|templateConfig\.json|\.env\.code-workspaces)$|(^|/)\.jemma/|(^|/)\.patches/' || true)"
prose_re='\.(md|txt|rst)$'
report "CI file referencing Foundry job tooling" \
  "$(grep_tree 'JEMMA_|osdk-app|foundry-artifacts-api' | cut -d: -f1 | sort -u | grep -vE "$prose_re" || true)"
report "Private registry config (.npmrc etc.)" \
  "$(grep_tree 'artifacts/api|_authToken=' | cut -d: -f1 | sort -u | grep -vE "$prose_re" || true)"

section "OSDK dependencies and generated SDK"
report "package.json @osdk/* dependencies" "$(grep_tree '"@osdk/[a-z-]+"[[:space:]]*:' | grep 'package.json' || true)"
report "postinstall 'osdk' scripts" "$(grep_tree '"postinstall"[[:space:]]*:[[:space:]]*"osdk' || true)"
sdk_imports="$(files | grep -E '\.(ts|tsx|js|jsx)$' | while IFS= read -r f; do
  grep -n -E "from ['\"]@[a-z0-9-]+/sdk['\"]" "$f" | sed "s#^#$f:#"; done)"
report "imports of a generated '@<app>/sdk' package" "$(printf '%s' "$sdk_imports" | cut -d: -f1,2)"
if [[ -n "$sdk_imports" ]]; then
  echo "      object types / functions imported from the generated SDK:"
  printf '%s\n' "$sdk_imports" | sed -nE 's/.*import \{([^}]*)\}.*/\1/p' | tr ',' '\n' |
    sed -E 's/^[[:space:]]+|[[:space:]]+$//g; s/^type //' | grep . | sort -u | sed 's/^/        - /'
fi

section "OSDK code usage"
report "@osdk/client, oauth, react, foundry imports" "$(grep_code "from ['\"]@osdk/")"
report "OSDK React hooks / provider" "$(grep_code 'useOsdk[A-Za-z]*\(|OsdkProvider|useOsdkClient')"
report "OAuth client creation / sign-in" "$(grep_code 'createPublicOauthClient|createConfidentialOauthClient|auth\.signIn\(')"
report "Ontology query syntax (\$where, \$groupBy, ...)" "$(grep_code '\$(and|or|eq|in|gte|lt|groupBy|select|count)\b')"
report "osdk-* meta tags / VITE_FOUNDRY_* variables" "$(grep_code 'name="osdk-|VITE_FOUNDRY_')"

section "Identifiers (masked)"
ids="$(files | while IFS= read -r f; do
  grep -I -n -o -E 'ri\.[a-z0-9-]+\.[a-z0-9-]+\.[a-z0-9-]+\.[0-9a-f-]{8,}|[a-z0-9-]+\.[a-z0-9-]+\.palantirfoundry\.com' "$f" 2>/dev/null |
    sed "s#^#$f:#"; done | mask | sort -u)"
report "resource IDs and Foundry hostnames" "$ids"

echo
echo "Total findings: $total"
if ((check)); then
  ((total == 0)) && { echo "CHECK PASSED: no Foundry/OSDK artifacts remain."; exit 0; }
  echo "CHECK FAILED"; exit 1
fi
exit 0
