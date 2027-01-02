#!/usr/bin/env bash
# order.sh legacy|nexus 2G|128M|new: an update with the commands of the note in its order, on MariaDB 11.8, then the search index
set -u; T=$1 L=$2; NEW=; [ $L = new ] && { NEW=1; L=2G; }; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0; U='mysql://root:root@127.0.0.1:3306/exponential'
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
ini=$(php --ini | sed -n 's/^Loaded Configuration File: *//p' | tr -d '"')
limit(){ sudo sed -i "s/^;* *memory_limit *=.*/memory_limit = $1/" "$ini"; php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'; }
one(){ c=0; yes yes 2>/dev/null | env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 /usr/bin/time -f '   peak of the largest process %M KB' "$@" > "$O/x" 2>&1 || c=$?; grep -E '   peak' "$O/x"; echo "   exit $c"; }
plain(){ echo "== $*" | cut -c1-200; one "$@"; grep -iE 'advisories' "$O/x" | sort -u
  if [ $c != 0 ]; then grep -iE 'Allowed memory size|out of memory' "$O/x" | sort -u | head -3 | cut -c1-250
    if [ $L = 128M ] && grep -qiE 'Allowed memory size|out of memory' "$O/x"; then echo "   NOT ENOUGH MEMORY with 128M; once more with 2G"; limit 2G; one "$@"; limit 128M; fi; fi
  [ $c = 0 ] && ok "$(echo "$*" | cut -c1-70)" || { no "$(echo "$*" | cut -c1-70)"; tail -40 "$O/x" | cut -c1-400; }; }
sudo apt-get install -y time > /dev/null 2>&1; php -v | head -1; docker exec db mariadb -h127.0.0.1 -uroot -proot -e "SELECT VERSION(); SHOW VARIABLES LIKE 'innodb_snapshot_isolation'"
V=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+')
limit 2G; cd "$HOME/plain"
if [ $T = legacy ]; then P=exponential-platform-legacy:v5.0.3.17 I=exponential-oss; elif [ $T = nexus13 ]; then P=exponential-platform-nexus:1.3 I=exponential-media; else P=exponential-platform-nexus:v1.2.0.18 I=exponential-media; fi
if [ "$NEW" ]; then N=${P%%:*}; W=src; [ $T = nexus ] && W=src12; [ $T = nexus13 ] && W=src13; plain composer create-project "se7enxweb/$N:dev-x" p --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/$W\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"dev-x\"}}}"; else plain composer create-project se7enxweb/$P p; fi; cd p || exit 1
echo "DATABASE_URL=\"$U?serverVersion=mariadb-$V&charset=utf8mb4\"" >> .env.local; grep -hE '^APP_ENV' .env .env.local
plain php bin/console exponential:install $I --no-interaction
logs(){ cat var/log/*.log 2>/dev/null | grep -E '\.(ERROR|CRITICAL|WARNING):' | grep -iE 'index|1020|Record has changed|SAVEPOINT' | grep -oE 'SQLSTATE\[[^]]*\]:? ?[^:]*: [0-9]+ [A-Za-z ]{0,70}|Unable to index[^{]{0,40}|Indexing [0-9]+ content items together failed' | sed -E 's/SAVEPOINT_?[A-Z0-9_]*/SAVEPOINT/g' | sort | uniq -c | sort -rn | head -6; for f in var/log/*.log; do [ -f "$f" ] && mv "$f" "$O/$(date +%s%N).log"; done; }
if [ $T = legacy ]; then echo "-- the project gets its files, as INSTALL.md says"; plain yarn install; plain yarn dev; plain yarn ibexa:build; fi
echo "-- after the installation"; php "$H/index.php" "$U"; logs
limit $L
if [ "$NEW" ]; then echo "-- a new project, no update"
elif [ $T = legacy ]; then
  plain composer update se7enxweb/exponential-platform-dxp-core se7enxweb/legacy-bridge se7enxweb/site-bundle se7enxweb/tagsbundle se7enxweb/sevenx_exponential_platform_v5_database_translator se7enxweb/exponential se7enxweb/fieldtype-richtext se7enxweb/bcwebsitestatistics lcobucci/jwt se7enxweb/ibexa-site-api se7enxweb/site-legacy-bundle se7enxweb/exponential-velocity se7enxweb/eztags --with-dependencies
  plain php bin/console cache:clear
  plain php bin/console ibexa:doctrine:migrations:migrate
  [ -d node_modules ] || plain yarn install
  plain yarn ibexa:build
  plain php bin/console cache:clear
else
  python3 -I "$H/conflict.py"
  plain composer update se7enxweb/exponential-platform-dxp-core se7enxweb/exponential-platform-dxp se7enxweb/core-persistence se7enxweb/fieldtype-richtext se7enxweb/richtext-datatype-bundle se7enxweb/i18n se7enxweb/rest se7enxweb/site-bundle se7enxweb/tagsbundle se7enxweb/bcwebsitestatistics se7enxweb/synergy se7enxweb/jwt se7enxweb/exponential-velocity se7enxweb/eztags --with-all-dependencies
  [ -d node_modules ] || plain yarn install
  plain composer ibexa-assets
  plain php bin/console cache:clear
fi
echo "-- errors during the update"; logs
php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & SRV=$!; sleep 3
pages="/"; [ "$NEW" ] && pages=; [ $T = legacy ] && pages="/ /admin/login /legacy_site/ /legacy_admin/user/login"
for p in $pages; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); echo "   $p: HTTP $s, $(stat -c %s "$O/page") bytes"; [ "$s" = 200 ] || { no "$p"; grep -oE "<title>[^<]*" "$O/page" | head -1; }; done
limit 2G
if [ $T = legacy ]; then mkdir -p tests; cp -r "$GITHUB_WORKSPACE/src/tests/DualKernel" tests/; for i in $(seq 150); do php tests/DualKernel/symfony_content.php write "order-$i" "Lighthouse number $i" > "$O/w" 2>&1 || { tail -3 "$O/w" | cut -c1-300; no "content $i"; }; done; fi
echo "-- content published by the platform"; php "$H/index.php" "$U"; logs
idx(){ c=0; n="$*"; yes yes 2>/dev/null | php bin/console exponential:reindex "$@" > "$O/r" 2>&1 || c=$?; echo "reindex $n: exit $c, $(grep -oE 'using .*process(es)?' "$O/r" | head -1), not indexed: $(grep -E 'not indexed' "$O/r" | sed 's/.*: //' | tr ',' '\n' | grep -c .)"; php "$H/index.php" "$U" | cut -c1-260; logs; }
iso(){ docker exec db mariadb -uroot -proot -h127.0.0.1 -e "SET GLOBAL innodb_snapshot_isolation=$1; SELECT 'innodb_snapshot_isolation', @@GLOBAL.innodb_snapshot_isolation" | tail -1; }
keep(){ php "$H/index.php" "$U" list > "$O/$1.list"; }
two(){ echo "-- $1, $2 editors at the same time, 25 items each"; at=$(( $(date +%s) + 12 )); files=; for e in $(seq $2); do php "$H/editor.php" "$1-$e" 25 $at > "$O/$1-$e" 2> "$O/$1-$e.err" & files="$files $O/$1-$e"; done; wait $(jobs -p | grep -v "^$SRV$"); php "$H/editors.php" "$U" $files; for e in $(seq $2); do [ -s "$O/$1-$e" ] || no "editor $1-$e gave no output"; done; for e in $(seq $2); do head -c 700 "$O/$1-$e.err"; done; logs; }
if [ -z "${EDITORS:-}" ]; then
echo "#### one process"; idx --processes=1; keep one; idx --processes=1 --iteration-count=3
echo "#### several processes"; for i in 1 2 3; do idx; done; idx --iteration-count=3
echo "#### as MariaDB before 11.6.2"; iso OFF; idx --processes=1; keep off1; idx; keep offn; idx --iteration-count=3; iso ON
echo "#### one process again"; idx --processes=1; keep again; [ $c = 0 ] || no "reindex in one process"
cmp "$O/off1.list" "$O/offn.list" && ok "variable OFF: several processes give the same index as one" || no "variable OFF: several processes, not the same index"
wc -l "$O"/*.list | head -4; cmp "$O/one.list" "$O/off1.list" && cmp "$O/again.list" "$O/off1.list" && ok "one process: the same items and words as without snapshot isolation" || no "one process: not the same index"
echo "#### the items without an entry"; php "$H/index.php" "$U" types
fi
echo "#### editors publish different content"; iso ON; two one 1; two on 2; two onb 2; two four 4; echo "#### the same items after a reindex in one process"; idx --processes=1; for w in one:1 on:2 onb:2 four:4; do files=; for e in $(seq ${w#*:}); do files="$files $O/${w%:*}-$e"; done; echo "-- ${w%:*}"; php "$H/editors.php" "$U" $files; done; iso OFF; two off 2; two offfour 4; iso ON
[ "${EDITORS:-}" ] && { echo "RESULT end"; exit $bad; }
c=0; php bin/console exponential:reindex --processes=1 < /dev/null > "$O/r" 2>&1 || c=$?; echo "without an answer: exit $c"; grep -ciE 'Continue' "$O/r"; grep -i 'Finished' "$O/r"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
