#!/usr/bin/env bash
# deadlocks.sh <rounds>: fills the search index again and again, with the old word indexer and with the corrected one.
set -euo pipefail
file=vendor/se7enxweb/exponential-platform-dxp-core/src/lib/Search/Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php
number() { php bin/console dbal:run-sql "$1" | grep -oE '[0-9]+' | head -n 1; }
items() { number 'SELECT COUNT(DISTINCT contentobject_id) AS n FROM ibexa_search_object_word_link' 2> /dev/null || number 'SELECT COUNT(DISTINCT contentobject_id) AS c FROM ezsearch_object_word_link'; }
links() { number 'SELECT COUNT(*) AS n FROM ibexa_search_object_word_link' 2> /dev/null || number 'SELECT COUNT(*) AS c FROM ezsearch_object_word_link'; }
deadlocks() { docker logs db 2>&1 | grep -c 'Transactions deadlock detected' || true; }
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
lost=0
for i in $(seq "$1"); do round 3 "old code, 3 processes, round $i"; if [ "$CODE" != 0 ] || [ "$ITEMS" != "$all" ]; then lost=$((lost + 1)); fi; done
cp "$RUNNER_TEMP/corrected.php" "$file"
echo 'REPLACED: the word indexer, by the corrected one'
bad=0
for i in $(seq "$1"); do round 3 "corrected code, 3 processes, round $i"; if [ "$CODE" != 0 ] || [ "$ITEMS" != "$all" ] || [ "$LINKS" != "$words" ]; then bad=$((bad + 1)); fi; done
echo "RESULT: the old code lost content in $lost of $1 rounds, the corrected code in $bad of $1"
test "$bad" = 0
test "$lost" -gt 0 || { echo 'The old code lost nothing, so this run shows nothing.'; exit 1; }
