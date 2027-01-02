#!/usr/bin/env bash
# prove.sh <base commit>, in the folder of the project
set -u
T=$RUNNER_TEMP; H=$(cd "$(dirname "$0")" && pwd); bad=0
sql() { docker exec mariadb mariadb -uroot -ptrial -N -e "$1" site 2>/dev/null; }
no() { echo "WRONG: $*"; bad=1; }
L=ibexa_search_object_word_link; W=ibexa_search_word
links() { sql "SELECT l.contentobject_id, w.word, l.identifier, COUNT(*) FROM $L l JOIN $W w ON w.id = l.word_id GROUP BY 1, 2, 3" | LC_ALL=C sort; }
items() { sql "SELECT COUNT(DISTINCT contentobject_id) FROM $L"; }
echo "after the installation: $(items) of $(sql 'SELECT COUNT(*) FROM ibexa_content WHERE status = 1') published items in the index"
links > "$T/installed"
php bin/console exponential:reindex --processes=1 > "$T/out" 2>&1 || no "one process"
links > "$T/one"; [ "$(wc -l < "$T/one")" -gt 1000 ] || no "nothing to compare"
cmp "$T/one" "$T/installed" && echo "right: the index of the installation is the one of one process, $(items) items, $(wc -l < "$T/one") lines" || no "the installation left something out"
echo "== an ordinary user of the database"
sql "CREATE USER 'site'@'%' IDENTIFIED BY 'site'; GRANT SELECT, INSERT, UPDATE, DELETE ON site.* TO 'site'@'%'"; sql "SHOW GRANTS FOR 'site'@'%'" | sed 's/PASSWORD.*//'
sed -i 's#//root:trial@#//site:site@#' .env.local; grep -c '//site:site@' .env.local
php bin/console doctrine:query:sql 'SELECT CURRENT_USER() AS who, @@innodb_snapshot_isolation AS isolation' 2>/dev/null | tail -n 6
for i in 1 2 3; do
  c=0; php bin/console exponential:reindex --processes=4 > "$T/out" 2>&1 || c=$?; links > "$T/now"
  [ $c = 0 ] && cmp "$T/one" "$T/now" && echo "right: 4 processes, $i: exit status 0, $(items) items, the same index" || no "4 processes, $i: exit status $c, $(items) items"
done
echo "== editors publish different content at the same time"
file=$(find vendor/se7enxweb/exponential-platform-dxp-core/src -path '*Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php'); cp "$file" "$T/fixed.php"
get() { curl -fsS -o "$1" "https://raw.githubusercontent.com/se7enxweb/core/$2/src/lib/Search/Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php"; }
get "$T/released.php" v6.0.0.11; get "$T/before.php" "$1"
export NOTE="$T/note"
for state in released before fixed; do
  python3 - "$T/$state.php" "$file" <<'P'
import re,sys
s=open(sys.argv[1]).read()
m=re.search(r"public function index\(FullTextData \$fullTextData\)[^{]*\{",s); assert m
s=s[:m.end()]+"\n        file_put_contents(getenv('NOTE'), $this->connection->isTransactionActive() ? \"caller\\n\" : \"own\\n\", FILE_APPEND);"+s[m.end():]
open(sys.argv[2],'w').write(s)
P
  php -l "$file" > /dev/null || no "$state"
  for n in 2 4; do for round in 1 2; do
    : > "$NOTE"; at=$(( $(date +%s) + 8 )); out=()
    for e in $(seq $n); do php "$H/editor.php" "$state-$n-$round-$e" 25 $at > "$T/e-$state-$n-$round-$e" 2> "$T/err-$e" & out+=("$T/e-$state-$n-$round-$e"); done; wait
    echo "-- $state, $n editors, $round; the index was written in a transaction of: $(sort "$NOTE" | uniq -c | tr -s ' ' | paste -sd,)"
    php "$H/editors.php" 'mysql://root:trial@127.0.0.1:3306/site' "${out[@]}" > "$T/e"; cat "$T/e"
    [ -s "$T/err-1" ] && head -n 3 "$T/err-1" | cut -c1-300
    if [ $state = fixed ]; then grep -q "in the search index $(( n * 25 )) of $(( n * 25 ))" "$T/e" || no "not every item of the editors is in the index"; fi
  done; done
done
cp "$T/fixed.php" "$file"
exit $bad
