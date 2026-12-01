#!/usr/bin/env bash
# Sample MPRIS PlaybackStatus for every player on the session bus.
# Usage: watch-mpris.sh [seconds] [interval]
# Prints player list once, then only status transitions with timestamps.

set -u

secs=${1:-15}
interval=${2:-0.5}

mapfile -t players < <(
  busctl --user list --no-legend 2>/dev/null |
    awk '$1 ~ /^org\.mpris\.MediaPlayer2\./ {print $1}'
)

if ((${#players[@]} == 0)); then
  echo "No MPRIS players on the session bus." >&2
  exit 1
fi

read_status() {
  busctl --user get-property "$1" /org/mpris/MediaPlayer2 \
    org.mpris.MediaPlayer2.Player PlaybackStatus 2>/dev/null |
    sed -E 's/^s "(.*)"$/\1/'
}

declare -A last

for p in "${players[@]}"; do
  last[$p]=$(read_status "$p")
  printf '%-55s %s\n' "$p" "${last[$p]:-unavailable}"
done

printf 'Sampling %ss, printing changes only...\n' "$secs"

end=$((SECONDS + secs))
while ((SECONDS < end)); do
  sleep "$interval"
  for p in "${players[@]}"; do
    status=$(read_status "$p")
    [[ -z $status ]] && continue
    if [[ ${last[$p]:-} != "$status" ]]; then
      printf '%s  %-45s -> %s\n' "$(date +%H:%M:%S)" "${p#org.mpris.MediaPlayer2.}" "$status"
      last[$p]=$status
    fi
  done
done
