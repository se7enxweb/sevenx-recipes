#!/usr/bin/env bash
# daily.sh <state>, in the folder of the project: editors publish different content at the same moment, every item in a process of its own
set -u
T=$RUNNER_TEMP; H=$(cd "$(dirname "$0")" && pwd); U='mysql://root:trial@127.0.0.1:3306/site'; bad=0; state=$1; : > "$T/all-$state"
for n in 2 4; do for round in 1 2; do
  at=$(( $(date +%s) + 6 )); : > "$T/items"
  for e in $(seq $n); do ( for i in $(seq 25); do php "$H/item.php" "$state-$n-$round-$e" "$i" $(( at + 3 * i )) 2> "$T/err-$e" | tail -n 1 >> "$T/items-$e"; done ) & done; wait
  for e in $(seq $n); do cat "$T/items-$e" >> "$T/items"; : > "$T/items-$e"; done
  cat "$T/items" >> "$T/all-$state"
  echo "-- $state, $n editors, $round"; php "$H/daily.php" "$U" "$T/items" | tee "$T/d" || bad=1
  [ "$(wc -l < "$T/items")" = $(( n * 25 )) ] || { echo "WRONG: $(wc -l < "$T/items") answers instead of $(( n * 25 ))"; head -n 3 "$T/err-1" | cut -c1-300; bad=1; }
  if [ "$state" = fixed ] && grep -q 'with an error |\|NOT in the index' "$T/d"; then echo "WRONG: errors or missing items with the change"; bad=1; fi
done; done
exit $bad
