#!/usr/bin/env bash
# Create a .env file from a template with generated secrets. Never overwrites,
# never prints secret values, writes the file with mode 600.
#
# Usage:
#   init-env.sh [--example FILE] [--out FILE] [--secret KEY[:BYTES]]...
#               [--https-flag KEY] [--set KEY=VALUE]...
#
# Options:
#   --example FILE     template to copy (default .env.example)
#   --out FILE         file to create (default .env)
#   --secret KEY[:N]   fill KEY with the environment variable of the same name if set
#                      (e.g. a Codespaces/CI secret), else N random bytes as hex
#                      (default 32 bytes = 64 hex characters); repeatable
#   --min-length N     reject injected secrets shorter than N characters (default 32;
#                      applies to keys generated with the default size)
#   --https-flag KEY   set KEY=true inside GitHub Codespaces (HTTPS), false elsewhere
#   --set KEY=VALUE    set a literal value; {{NAME}} is replaced by the value of an
#                      earlier --secret NAME (e.g. a database URL); repeatable
#   -h, --help         show this help
#
# Keys not present in the template are appended. Exit 0 if the file exists already.
set -euo pipefail

usage() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "$0"; }

example=".env.example" out=".env" min_len=32 https_key=""
declare -a order=()
declare -A value=() default_size=()
while (($#)); do
  case "$1" in
    --example) example="${2:?}"; shift 2 ;;
    --out) out="${2:?}"; shift 2 ;;
    --min-length) min_len="${2:?}"; shift 2 ;;
    --secret)
      spec="${2:?}"; key="${spec%%:*}"; bytes=32; [[ "$spec" == *:* ]] && bytes="${spec#*:}"
      if [[ -n "${!key:-}" ]]; then
        value[$key]="${!key}"
      else
        value[$key]="$(openssl rand -hex "$bytes")"
      fi
      [[ "$spec" == *:* ]] || default_size[$key]=1
      order+=("$key"); shift 2 ;;
    --https-flag) https_key="${2:?}"; shift 2 ;;
    --set)
      kv="${2:?}"; key="${kv%%=*}"; val="${kv#*=}"
      for k in "${!value[@]}"; do val="${val//\{\{$k\}\}/${value[$k]}}"; done
      value[$key]="$val"; order+=("$key"); shift 2 ;;
    -h | --help) usage; exit 0 ;;
    *) echo "init-env: unknown option $1 (see --help)" >&2; exit 2 ;;
  esac
done

if [[ -e "$out" ]]; then
  echo "init-env: $out already exists; leaving it unchanged."
  exit 0
fi
[[ -f "$example" ]] || { echo "init-env: template $example not found" >&2; exit 1; }

for k in "${!default_size[@]}"; do
  if ((${#value[$k]} < min_len)); then
    echo "init-env: $k must be at least $min_len characters." >&2
    exit 1
  fi
done
if [[ -n "$https_key" ]]; then
  value[$https_key]=$([[ "${CODESPACES:-}" == "true" ]] && echo true || echo false)
  order+=("$https_key")
fi

umask 077
tmp="$(mktemp "$out.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
declare -A written=()
while IFS= read -r line || [[ -n "$line" ]]; do
  key="${line%%=*}"
  if [[ "$line" == *=* && "$line" != \#* && -n "${value[$key]+x}" ]]; then
    printf '%s=%s\n' "$key" "${value[$key]}"
    written[$key]=1
  else
    printf '%s\n' "$line"
  fi
done <"$example" >"$tmp"
for k in "${order[@]+"${order[@]}"}"; do
  [[ -n "${written[$k]+x}" ]] || { printf '%s=%s\n' "$k" "${value[$k]}" >>"$tmp"; written[$k]=1; }
done

mv "$tmp" "$out"
chmod 600 "$out"
trap - EXIT
echo "init-env: created $out (${#order[@]} value(s) set; secrets not shown)."
