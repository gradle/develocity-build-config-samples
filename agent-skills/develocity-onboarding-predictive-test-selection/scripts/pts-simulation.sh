#!/usr/bin/env bash
# Fetches the PTS Simulator's per-task numbers for one project from a Develocity server, as JSON.
#
#   pts-simulation.sh <server url> <project> [days=28] [profile=standard] [tags] [end=now]
#
# An empty <project> ("") returns every project the key may see; an empty [tags] means none. [end] is
# the window's end as YYYY-MM-DDTHH:MM:SSZ, to look back at an earlier period.
#
# The request goes through develocity-api.sh of the develocity-onboarding-shared folder, installed
# next to this skill: it takes the user's access key for the server's host without showing it, and
# makes no request when there is none.
#
# Prints the response body on stdout and "HTTP <status>" on stderr (000 when the server cannot be reached).
# Exits 0 on a 200, 1 on any other status, 2 on a usage error and 3 when no access key is found.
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

api="$(dirname "$0")/../../develocity-onboarding-shared/scripts/develocity-api.sh"
if [[ ! -f "$api" ]]; then
  echo "develocity-onboarding-shared is not installed next to this skill" >&2
  exit 2
fi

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

status=0
bash "$api" "$server" /predictive-test-selection/info/simulation-performance "${params[@]}" || status=$?
echo "(window ${start} to ${end}, profile ${profile})" >&2
exit "$status"
