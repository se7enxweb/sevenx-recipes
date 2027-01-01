#!/usr/bin/env bash
# deadlocks.sh <rounds>: fills the search index again and again, with the old word indexer and with the corrected one.
set -euo pipefail
file=vendor/se7enxweb/exponential-platform-dxp-core/src/lib/Search/Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php
# Asks MySQL itself: the console prints a result in another way on each line
number() { docker exec db mysql -uroot -ptest -N -B nexus -e "$1" 2> /dev/null; }
links=$(number "SELECT table_name FROM information_schema.tables WHERE table_schema = 'nexus' AND table_name IN ('ibexa_search_object_word_link', 'ezsearch_object_word_link') ORDER BY table_name DESC LIMIT 1")
echo "table: $links"
items() { number "SELECT COUNT(DISTINCT contentobject_id) FROM $links"; }
links() { number "SELECT COUNT(*) FROM $links"; }
# Counted since the start of the server; its log has them only as notes, which it leaves out
deadlocks() { number "SELECT count FROM information_schema.innodb_metrics WHERE name = 'lock_deadlocks' AND status = 'enabled'"; }
round() {
  local code=0 before; before=$(deadlocks)
  php bin/console exponential:reindex --processes="$1" > "$RUNNER_TEMP/reindex.txt" 2>&1 || code=$?
  ITEMS=$(items); LINKS=$(links); CODE=$code
  echo "$2: exit code $code, $ITEMS items and $LINKS words of items in the index, $(($(deadlocks) - before)) deadlocks; $(grep -oE '[0-9]+ of [0-9]+ content items could not' "$RUNNER_TEMP/reindex.txt" || echo 'none reported as missing')"
}
round 1 'one process'
test "$CODE" = 0
all=$ITEMS; words=$LINKS
cp "$file" "$RUNNER_TEMP/old.php"
test "$all" -gt 200
lost=0
for i in $(seq "$1"); do round 3 "old code, 3 processes, round $i"; if [ "$CODE" != 0 ] || [ "$ITEMS" != "$all" ]; then lost=$((lost + 1)); fi; done
cp "$RUNNER_TEMP/corrected.php" "$file"
met=$(deadlocks)
echo 'REPLACED: the word indexer, by the corrected one'
bad=0
for i in $(seq "$1"); do round 3 "corrected code, 3 processes, round $i"; if [ "$CODE" != 0 ] || [ "$ITEMS" != "$all" ] || [ "$LINKS" != "$words" ]; then bad=$((bad + 1)); fi; done
met=$(($(deadlocks) - met))
echo "RESULT: the old code lost content in $lost of $1 rounds, the corrected code in $bad of $1, with $met deadlocks"
test "$bad" = 0
test "$lost" -gt 0 || { echo 'The old code lost nothing, so this run shows nothing.'; exit 1; }
test "$met" -gt 0 || { echo 'The corrected code met no deadlock, so this run shows nothing.'; exit 1; }
