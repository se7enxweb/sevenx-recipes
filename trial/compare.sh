#!/usr/bin/env bash
# compare.sh, in the folder of the project: four ways to fill the index, each 3 times with 4 processes, against one process
set -u
sql() { docker exec mariadb mariadb -uroot -ptrial -N -e "$1" site 2>/dev/null; }
L=ibexa_search_object_word_link; W=ibexa_search_word
missing() { sql "SELECT c.id FROM ibexa_content c WHERE c.status = 1 AND NOT EXISTS (SELECT 1 FROM $L l WHERE l.contentobject_id = c.id) ORDER BY c.id" | paste -sd,; }
numbers() {
  echo "published items in the database $(sql 'SELECT COUNT(*) FROM ibexa_content WHERE status = 1'), items in the index $(sql "SELECT COUNT(DISTINCT contentobject_id) FROM $L"), not in the index [$(missing | cut -c1-200)], links $(sql "SELECT COUNT(*) FROM $L"), words $(sql "SELECT COUNT(DISTINCT word) FROM $W"), words stored twice $(sql "SELECT COUNT(*) - COUNT(DISTINCT word) FROM $W"), counters that differ from the links $(sql "SELECT COUNT(*) FROM $W w WHERE w.object_count <> (SELECT COUNT(DISTINCT l.contentobject_id) FROM $L l WHERE l.word_id = w.id)")"
}
links() { sql "SELECT l.contentobject_id, w.word, l.identifier, COUNT(*) FROM $L l JOIN $W w ON w.id = l.word_id GROUP BY 1, 2, 3" | LC_ALL=C sort; }
counters() { sql "SELECT word, SUM(object_count) FROM $W GROUP BY word" | LC_ALL=C sort; }
differ() { diff "$1" "$2" | grep -c '^[<>]' || true; }
T=$RUNNER_TEMP
echo "after the installation: $(numbers)"
sql "SELECT VERSION(), @@transaction_isolation" ; sql "SHOW VARIABLES WHERE Variable_name IN ('innodb_snapshot_isolation','binlog_format','log_bin')"
file=$(find vendor/se7enxweb/exponential-platform-dxp-core/src -path '*Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php'); [ -f "$file" ] || exit 1
cp "$file" "$T/original.php"; export TRIES="$T/tries"
one() { # way, processes
  python3 ../trial/trial/variant3.py "$T/original.php" "$file" "$1" && php -l "$file" > /dev/null || exit 1
  : > "$TRIES"; local status=0 start; start=$(date +%s.%N)
  php bin/console exponential:reindex --processes="$2" > "$T/out" 2>&1 || status=$?
  printf '%s, %s process(es): exit status %s, %.1f s\n' "$1" "$2" "$status" "$(echo "$(date +%s.%N) - $start" | bc)"
  echo "    $(numbers)"
  echo "    tries that failed: $(sort "$TRIES" | uniq -c | tr -s ' ' | paste -sd,)"
  grep -E '^[0-9]+ of [0-9]+ content items' "$T/out" | tail -n 1 | sed 's/^/    /'
  grep -vE 'Deprecated|^$|Re-|Finished|index|=|content' "$T/out" | head -n 3 | cut -c1-200
  return 0
}
one recognize 1
links > "$T/links"; counters > "$T/counters"
[ "$(wc -l < "$T/links")" -gt 1000 ] || { echo 'WRONG: nothing to compare'; exit 1; }
echo '== does the counter show a missing item?'
id=$(sql "SELECT MAX(contentobject_id) FROM $L"); sql "DELETE FROM $L WHERE contentobject_id = $id"
echo "item $id taken out: $(numbers)"; missing | tr , '\n' | grep -qx "$id" || { echo 'WRONG: the counter does not see it'; exit 1; }
one recognize 1
echo "    against the first one: $(links > "$T/l"; differ "$T/links" "$T/l") links and $(counters > "$T/c"; differ "$T/counters" "$T/c") counters differ"
for way in recognize committed snapshot lock; do
  for i in 1 2 3; do
    one $way 4
    links > "$T/l"; counters > "$T/c"
    echo "    against one process: $(differ "$T/links" "$T/l") links and $(differ "$T/counters" "$T/c") counters differ"
  done
done
cp "$T/original.php" "$file"
