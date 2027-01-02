#!/usr/bin/env bash
# order.sh legacy|nexus 2G|128M: an update with the commands of the note in its order, on MariaDB 11.8, then the search index
set -u; T=$1 L=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0; U='mysql://root:root@127.0.0.1:3306/exponential'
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
if [ $T = legacy ]; then P=exponential-platform-legacy:v5.0.3.17 I=exponential-oss; else P=exponential-platform-nexus:v1.2.0.18 I=exponential-media; fi
plain composer create-project se7enxweb/$P p; cd p || exit 1
echo "DATABASE_URL=\"$U?serverVersion=mariadb-$V&charset=utf8mb4\"" >> .env.local; grep -hE '^APP_ENV' .env .env.local
plain php bin/console exponential:install $I
logs(){ cat var/log/*.log 2>/dev/null | grep -iE 'Unable to index|1020|Record has changed' | sed 's/^\[[^]]*\] //' | cut -c1-330 | sort | uniq -c | sort -rn | head -${1:-4}; : > "$O/none"; for f in var/log/*.log; do [ -f "$f" ] && mv "$f" "$O/$(date +%s%N).log"; done; }
echo "-- after the installation"; php "$H/index.php" "$U"; logs
limit $L
if [ $T = legacy ]; then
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
php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & sleep 3
pages="/"; [ $T = legacy ] && pages="/ /admin/login /legacy_site/ /legacy_admin/user/login"
for p in $pages; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); echo "   $p: HTTP $s, $(stat -c %s "$O/page") bytes"; [ "$s" = 200 ] || no "$p"; done
limit 2G
if [ $T = legacy ]; then mkdir -p tests; cp -r "$GITHUB_WORKSPACE/src/tests/DualKernel" tests/; for i in 1 2 3 4 5 6 7 8; do php tests/DualKernel/symfony_content.php write "order-$i" "Lighthouse number $i" > "$O/w" 2>&1 || { tail -3 "$O/w" | cut -c1-300; no "content $i"; }; done; fi
echo "-- content published by the platform"; php "$H/index.php" "$U"; logs
echo "#### reindex in several processes, $(nproc) cores"
for i in 1 2 3; do for n in "" "--iteration-count=3"; do c=0; php bin/console exponential:reindex $n < /dev/null > "$O/r" 2>&1 || c=$?; echo "run $i $n: exit $c"; grep -E 'parallel|single|not indexed' "$O/r" | cut -c1-250; php "$H/index.php" "$U"; logs 3; done; done
echo "#### reindex in one process"
for i in 1 2; do for n in "" "--iteration-count=3"; do c=0; yes yes 2>/dev/null | php bin/console exponential:reindex --processes=1 $n > "$O/r" 2>&1 || c=$?; echo "run $i --processes=1 $n: exit $c"; grep -E 'parallel|single|not indexed' "$O/r" | cut -c1-250; php "$H/index.php" "$U"; logs 3; [ $c = 0 ] || no "reindex in one process"; done; done
c=0; php bin/console exponential:reindex --processes=1 < /dev/null > "$O/r" 2>&1 || c=$?; echo "without an answer: exit $c"; grep -ciE 'Continue' "$O/r"; grep -i 'Finished' "$O/r"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
