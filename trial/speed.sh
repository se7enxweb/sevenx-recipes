#!/usr/bin/env bash
# speed.sh <label> <file for the front pages>: time of pages that no cache has, and the front pages to compare
set -eo pipefail
base=http://127.0.0.1:8081; label=$1
for path in /fitness/why-track-your-workouts /fitness /trialword/forward /trialmodule/hello; do
  for i in $(seq 5); do curl -s -L -o /dev/null "$base$path?warm=$RANDOM$i"; done
  for i in $(seq 60); do curl -s -L -m 60 -o /dev/null -w '%{time_total}\n' "$base$path?n=$label$i$RANDOM"; done | sort -n > "$RUNNER_TEMP/times"
  kernel=$(curl -s -L -o /dev/null -D - "$base$path?k=$RANDOM" | tr -d '\r' | awk -F': ' 'tolower($1) == "x-trial-kernel" { v = $2 } END { print v }')
  echo "speed $label: $path: median $(sed -n 30p "$RUNNER_TEMP/times") s, fastest $(sed -n 1p "$RUNNER_TEMP/times") s, 90% $(sed -n 54p "$RUNNER_TEMP/times") s, Exponential started: $kernel"
done
mkdir -p "$2"
for path in / /bold_eng/ /legacy_site/ /legacy_admin/; do
  name=$(echo "$path" | tr -d /); name=${name:-front}
  code=$(curl -s -L -m 120 -o "$2/$name.raw" -w '%{http_code}' "$base$path")
  # what differs with every request
  sed -E 's/(value|content|data-csrf-token)="[A-Za-z0-9_.+/=-]{20,}"/\1="-"/g; s/[0-9]+([.,][0-9]+)? (ms|sec|msec)//g; s/_token=[A-Za-z0-9_.-]+//g' "$2/$name.raw" \
    | perl -0pe 's/<!--exp-debug-bar-->.*?<!--\/exp-debug-bar-->/<!--bar-->/gs; s/data-exp-passkey-options="[^"]*"/data-exp-passkey-options="-"/g' > "$2/$name"
  echo "front $label: $path: $code, $(stat -c %s "$2/$name.raw") bytes, $(tr '\n' ' ' < "$2/$name" | grep -oiE '<title>[^<]*' | head -n 1)"
done
