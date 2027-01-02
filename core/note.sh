#!/usr/bin/env bash
# note.sh <sqlite|mariadb> <memory limit of the update>: a project of 1.3.0.22 with a lost content type, then the commands of the note of
# 1.3.0.23 as written, in an environment without any variable of the workflow and in the project's default environment (dev)
set -u; DB=$1 MEM=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8)
run(){ echo "== $*"; c=0; "${E[@]}" "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; sed -i 's/\x1b\[[0-9;]*m//g' "$O/x"; grep -E '^  - (Upgr|Down|Inst|Remov)[a-z]+ [^:]*$|advisor|WARN|Allowed memory' "$O/x" | sort -u | cut -c1-170 | head -40; return $c; }
plain(){ set -- "$@" ""; n="$1 $2 ${3:0:60}"; set -- "${@:1:$#-1}"; run "$@" && ok "$n" || { no "$n"; tail -40 "$O/x" | cut -c1-400; }; }
mem(){ f=$(php --ini | sed -n 's/^Loaded Configuration File: *//p' | tr -d '"'); sudo sed -i "s/^;* *memory_limit *=.*/memory_limit = $1/" "$f"; [ "$("${E[@]}" php -r 'echo ini_get("memory_limit");')" = "$1" ] && echo "memory_limit $1" || no "the php.ini does not count"; }
sql(){ if [ $DB = sqlite ]; then sqlite3 -header var/data_dev.db < "$1"; else docker exec -i db mariadb -uroot -proot nexus < "$1"; fi; }
leg(){ s=$1; shift; echo "-- $s $*"; "${E[@]}" php bin/console --siteaccess=legacy_admin ezpublish:legacy:script ../tests/DualKernel/$s.php "$@" > "$O/l" 2>&1; grep -E '^(ok|FAILED|PASS|FAIL)|rror|ception' "$O/l" | cut -c1-400 | head -20; grep -q '^PASS' "$O/l"; }
plat(){ "${E[@]}" php bin/console cache:pool:clear --all > /dev/null 2>&1; "${E[@]}" php tests/DualKernel/edit_content.php existing "$1" > "$O/l" 2>&1; c=$?; grep -vE '^(PHP )?Deprecated|^$' "$O/l" | cut -c1-300 | tail -25; return $c; }
"${E[@]}" env; php -v | head -1; node -v; composer --version; git config --global user.email t@example.com; git config --global user.name t
mem 2G; mkdir -p "$HOME/plain"; cd "$HOME/plain"
plain composer create-project se7enxweb/exponential-platform-nexus:1.3.0.22 p; cd p || exit 1
grep -hE '^APP_ENV' .env .env.local 2>/dev/null
if [ $DB = sqlite ]; then echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_dev.db"' >> .env.local; else echo 'DATABASE_URL="mysql://root:root@127.0.0.1:3306/nexus?serverVersion=10.11.0-MariaDB&charset=utf8mb4"' >> .env.local; fi
plain php bin/console exponential:install exponential-media --no-interaction
# the files of the website, as the guide of the installation says: an existing project has them
plain yarn install
plain yarn build:dev
plain php bin/console cache:clear
\cp "$H"/{legacy_editing,legacy_classes,legacy_content,edit_content,admin_pages}.php tests/DualKernel/
echo "#### the fault of 1.3.0.22"
composer show se7enxweb/exponential | grep -E '^source'
leg legacy_editing --run=lost
sql "$H/find.sql" | tee "$O/found"; [ "$(grep -c legacy_lost "$O/found")" = 1 ] && ok "the statement finds the lost type" || no "the statement finds the lost type"
echo "#### the note of 1.3.0.23"; mem "$MEM"
if ! run composer update se7enxweb/exponential se7enxweb/fieldtype-richtext --with-dependencies; then
  tail -15 "$O/x" | cut -c1-300; echo "::warning::the update needs more than $MEM"; mem 2G
  plain composer update se7enxweb/exponential se7enxweb/fieldtype-richtext --with-dependencies
else ok "composer update with memory_limit $MEM"; fi
composer show se7enxweb/exponential | grep -E '^source'; composer show se7enxweb/fieldtype-richtext | grep -E '^versions'
git status --short 2>/dev/null | head -20
if [ -d node_modules ]; then echo "   node_modules is there"; else plain yarn install; fi
plain composer ibexa-assets
plain php bin/console cache:clear
echo "#### the repair"
sql "$H/find.sql"; sql "$H/repair.sql" && ok "the repair statements run" || no "the repair statements run"
[ -z "$(sql "$H/find.sql")" ] && ok "nothing to find after the repair" || no "nothing to find after the repair"
plain php bin/console cache:pool:clear --all
plain php bin/console cache:clear
plain php bin/console ezpublish:legacy:script bin/php/ezcache.php --clear-all
echo "#### afterwards"
leg legacy_content --run=lost && leg legacy_classes --run=lost && plat lost && ok "the repaired type works in both systems" || no "the repaired type works in both systems"
leg legacy_editing --run=new && leg legacy_classes --run=new && plat new && ok "a new type works in both systems" || no "a new type works in both systems"
"${E[@]}" php -S 127.0.0.1:8080 -t public public/index.php > "$O/server.log" 2>&1 &
sleep 3; for u in / /adminui/login /legacy_admin/user/login; do c=$(curl -sL -m 180 -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$u"); [ "$c" = 200 ] && ok "$u $c" || { no "$u $c"; head -c 600 "$O/page"; }; done
"${E[@]}" php tests/DualKernel/admin_pages.php http://127.0.0.1:8080 /adminui /dashboard || no "pages of the administration"
echo "#### the installed versions"; composer show --no-ansi 2>/dev/null | grep -E "^(se7enxweb|lcobucci|twig|symfony/symfony)" | tr -s " " | cut -d" " -f1-3
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
