#!/usr/bin/env bash
# Fetches the PTS Simulator's per-task numbers for one project from a Develocity server, as JSON.
#
#   pts-simulation.sh <server url> <project> [days=28] [profile=standard] [tags] [end=now]
#
# An empty <project> ("") returns every project the key may see; an empty [tags] means none. [end] is
# the window's end as YYYY-MM-DDTHH:MM:SSZ, to look back at an earlier period.
#
# The access key is taken from DEVELOCITY_ACCESS_KEY (host=key or host1,host2=key entries separated
# by ';') or from the Gradle or Maven keys.properties for the server's host, and goes only into the
# request header, through stdin. It is never printed. Without a key the request is anonymous.
#
# Prints the response body on stdout and "HTTP <status>" on stderr (000 when the server cannot be reached).
# Exits 1 unless the status is 200.
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "usage: $0 <server url> <project> [days=28] [profile=standard] [tags] [end=YYYY-MM-DDTHH:MM:SSZ]" >&2
  exit 2
fi

server="${1%/}"
project="$2"
days="${3:-28}"
profile="${4:-standard}"
tags="${5:-}"
end="${6:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"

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
  return 0
}

# GNU date first, then BSD date (macOS).
epoch_of() {
  date -u -d "$1" +%s 2>/dev/null || date -u -j -f %Y-%m-%dT%H:%M:%SZ "$1" +%s 2>/dev/null
}
iso_of() {
  date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ
}

if ! [[ "$days" =~ ^[0-9]+$ && "$end" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] \
    || ! end_epoch="$(epoch_of "$end")"; then
  echo "days must be a number and end YYYY-MM-DDTHH:MM:SSZ, got '$days' and '$end'" >&2
  exit 2
fi
start="$(iso_of $((end_epoch - 10#$days * 86400)))"

params=(
  --data-urlencode "startTimeMin=${start}"
  --data-urlencode "startTimeMax=${end}"
  --data-urlencode "selectionProfile=${profile}"
)
if [[ -n "$project" ]]; then
  params+=(--data-urlencode "project=${project}")
fi
if [[ -n "$tags" ]]; then
  params+=(--data-urlencode "tags=${tags}")
fi

body="$(mktemp)"
trap 'rm -f "$body"' EXIT

key="$(key_for_host)"
if [[ -n "$key" ]]; then
  status="$(printf 'Authorization: Bearer %s\n' "$key" | curl -sS -G -H @- -o "$body" -w '%{http_code}' \
    "${params[@]}" "${server}/predictive-test-selection/info/simulation-performance" || true)"
else
  status="$(curl -sS -G -o "$body" -w '%{http_code}' \
    "${params[@]}" "${server}/predictive-test-selection/info/simulation-performance" || true)"
fi
unset key

cat "$body"
echo "HTTP ${status} (window ${start} to ${end}, profile ${profile})" >&2
[[ "$status" == "200" ]]
