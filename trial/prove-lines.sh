#!/usr/bin/env bash
# prove-lines.sh, in the folder of the project: the index after the installation, with several processes, and with editors
set -u
T=$RUNNER_TEMP; H=$(cd "$(dirname "$0")" && pwd); bad=0; U='mysql://root:trial@127.0.0.1:3306/site'
no() { echo "WRONG: $*"; bad=1; }
list() { php "$H/index.php" "$U" list > "$T/$1"; }
echo "after the installation: $(php "$H/index.php" "$U" | cut -c1-90)"; list installed
c=0; yes yes 2>/dev/null | php bin/console exponential:reindex --processes=1 > "$T/out" 2>&1 || c=$?
echo "one process: exit status $c, $(php "$H/index.php" "$U" | cut -c1-90)"; [ $c = 0 ] || no "one process"; list one
[ "$(wc -l < "$T/one")" -gt 1000 ] || no "nothing to compare"
cmp "$T/one" "$T/installed" && echo "right: the installation left nothing out, $(wc -l < "$T/one") lines" || no "the installation left something out"
for i in 1 2 3; do
  c=0; yes yes 2>/dev/null | php bin/console exponential:reindex --processes=4 > "$T/out" 2>&1 || c=$?; list now
  [ $c = 0 ] && cmp "$T/one" "$T/now" && echo "right: 4 processes, $i: exit status 0, the same index" || { no "4 processes, $i: exit status $c, $(php "$H/index.php" "$U" | cut -c1-90)"; tail -n 4 "$T/out" | cut -c1-300; }
done
sql() { docker exec mariadb mariadb -uroot -ptrial -N -e "$1" site; }
sql "CREATE USER 'site'@'%' IDENTIFIED BY 'site'; GRANT SELECT, INSERT, UPDATE, DELETE ON site.* TO 'site'@'%'"
sed -i 's#//root:trial@#//site:site@#' .env.local
c=0; (yes yes 2>/dev/null | php bin/console exponential:reindex --processes=4 > "$T/out" 2>&1; echo $? > "$T/status") & 
: > "$T/users"; while [ ! -s "$T/status" ]; do sql "SELECT user FROM information_schema.processlist WHERE db = 'site' AND host <> 'localhost'" >> "$T/users"; sleep 0.3; done; wait; list now
echo "users of the database meanwhile: $(sort "$T/users" | uniq -c | tr -s ' ' | paste -sd,)"
[ "$(cat "$T/status")" = 0 ] && cmp "$T/one" "$T/now" && [ "$(sort -u "$T/users")" = site ] && echo "right: an ordinary user, 4 processes, the same index" || no "an ordinary user: exit status $(cat "$T/status")"
for n in 2 4; do for round in 1 2; do
  at=$(( $(date +%s) + 10 )); out=()
  for e in $(seq $n); do php "$H/editor.php" "$n-$round-$e" 25 $at > "$T/e-$n-$round-$e" 2> "$T/err-$e" & out+=("$T/e-$n-$round-$e"); done; wait
  echo "-- $n editors, $round"; php "$H/editors.php" "$U" "${out[@]}" > "$T/e"; cat "$T/e"; [ -s "$T/err-1" ] && head -n 3 "$T/err-1" | cut -c1-300
  grep -q "in the search index $(( n * 25 )) of $(( n * 25 ))" "$T/e" || no "not every item of the editors is in the index"
done; done
exit $bad
