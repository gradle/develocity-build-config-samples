#!/usr/bin/env bash
# Calls the Develocity API with the user's own access key.
#
#   develocity-api.sh <server url> <path> [curl argument...]
#
# <path> starts with a slash, e.g. /api/builds. Each query parameter goes in a --data-urlencode
# argument (the request is a GET), e.g. --data-urlencode maxBuilds=1.
#
# The access key is taken, for the server's host, from DEVELOCITY_ACCESS_KEY (host=key or
# host1,host2=key entries separated by ';'), else from the Gradle keys file, else from the Maven keys
# file, else from their Gradle Enterprise predecessors (GRADLE_ENTERPRISE_ACCESS_KEY and the
# gradle-enterprise keys files), which the build tools still read. It goes only into the request
# header, through stdin, so it shows neither in the command nor in the process list. It is never
# printed.
#
# A status other than 200, 401, 403 and 404 (a 5xx, a 429), or no answer, is retried up to
# DEVELOCITY_API_RETRIES times (default 3), DEVELOCITY_API_RETRY_DELAY seconds apart (default 30).
#
# Prints the response body on stdout and "HTTP <status>" on stderr (000 when the server cannot be
# reached, with curl's error). Exits 0 when the status is 200, 1 for any other status, 2 on a usage
# error, and 3 when no access key is found for the server's host (no request is made).
set -euo pipefail

if [[ $# -lt 2 || "$2" != /* ]]; then
  echo "usage: $0 <server url> </path> [curl argument...]" >&2
  exit 2
fi

server="${1%/}"
path="$2"
shift 2

host="${server#*://}"
host="${host%%/*}"
host="${host%%:*}"

# Reads "host1,host2=key" lines on stdin and prints the key of the first line that names $host.
key_in() {
  local line h key
  local -a hosts
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" == *=* && "$line" != \#* ]] || continue
    IFS=',' read -ra hosts <<< "${line%%=*}"
    for h in "${hosts[@]}"; do
      if [[ "${h//[[:space:]]/}" == "$host" ]]; then
        key="${line#*=}"
        printf '%s' "${key//[[:space:]]/}"
        return 0
      fi
    done
  done
  return 1
}

key_for_host() {
  local file
  if [[ -n "${DEVELOCITY_ACCESS_KEY:-}" ]] && tr ';' '\n' <<< "$DEVELOCITY_ACCESS_KEY" | key_in; then
    return
  fi
  for file in "${GRADLE_USER_HOME:-$HOME/.gradle}/develocity/keys.properties" "$HOME/.m2/.develocity/keys.properties"; do
    [[ -f "$file" ]] && key_in < "$file" && return
  done
  if [[ -n "${GRADLE_ENTERPRISE_ACCESS_KEY:-}" ]] && tr ';' '\n' <<< "$GRADLE_ENTERPRISE_ACCESS_KEY" | key_in; then
    return
  fi
  for file in "${GRADLE_USER_HOME:-$HOME/.gradle}/enterprise/keys.properties" "$HOME/.m2/.gradle-enterprise/keys.properties"; do
    [[ -f "$file" ]] && key_in < "$file" && return
  done
  return 0
}

key="$(key_for_host)"
if [[ -z "$key" ]]; then
  echo "No access key for ${host}" >&2
  exit 3
fi

retries="${DEVELOCITY_API_RETRIES:-3}"
delay="${DEVELOCITY_API_RETRY_DELAY:-30}"

body="$(mktemp)"
err="$(mktemp)"
trap 'rm -f "$body" "$err"' EXIT

attempt=0
while :; do
  status="$(printf 'Authorization: Bearer %s\n' "$key" | curl -sS -G --connect-timeout 20 -H @- -o "$body" -w '%{http_code}' \
    "$@" "${server}${path}" 2>"$err" || true)"
  [[ -n "$status" ]] || status=000
  case "$status" in
    200 | 401 | 403 | 404) break ;;
  esac
  ((attempt++)) || true
  ((attempt <= retries)) || break
  sleep "$delay"
done
unset key

cat "$body"
if [[ "$status" == "000" && -s "$err" ]]; then
  echo "HTTP 000: $(tail -n 1 "$err")" >&2
else
  echo "HTTP ${status}" >&2
fi
[[ "$status" == "200" ]]
