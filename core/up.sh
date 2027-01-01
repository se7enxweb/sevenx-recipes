#!/usr/bin/env bash
# up.sh <template> <version> <last core> <next core> <install type> <admin path> <database>: a released project, its production
# container built, then the commands of the release note; after each step front page, content page, sign-in by click, publish, search
set -u; T=$1 V=$2 L=$3 N=$4 W=$5 A=$6 DB=$7; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; C=se7enxweb/exponential-platform-dxp-core; PV=$(php -r 'echo PHP_MAJOR_VERSION,".",PHP_MINOR_VERSION;')
err(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)' | tail -"${2:-15}" | cut -c1-300; }
ver(){ composer show "$1" 2>/dev/null | sed -n 's/^versions *: \* *//p'; }
has(){ python3 -c "import json,sys;sys.exit(0 if '$2' in json.load(open('$1')).get('scripts',{}) else 1)" 2>/dev/null; }
git -C "$GITHUB_WORKSPACE/core" log -1 --format='core under test: %H %s'
c=0; composer create-project se7enxweb/$T:$V p --no-progress --no-ansi > "$O/c" 2>&1 || c=$?; [ $c = 0 ] && ok "create-project $T $V" || { no "create-project, exit $c"; err "$O/c" 25; exit 1; }; cd p
case $DB in mysql) U='mysql://root:root@127.0.0.1:3306/exponential?serverVersion=8.4.0&charset=utf8mb4';; postgresql) U='postgresql://exponential:exponential@127.0.0.1:5432/exponential?serverVersion=16&charset=utf8';; *) U='sqlite:///%kernel.project_dir%/var/data.db';; esac
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$U\""; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
if [ "$(ver $C)" != "$L" ]; then c=0; echo "the project came with $(ver $C)"; composer update $C --with "$C:$L" --with-dependencies --no-progress --no-ansi > "$O/r" 2>&1 || c=$?; [ $c = 0 ] || { no "to $L, exit $c"; err "$O/r" 25; exit 1; }; fi
[ "$(ver $C)" = "$L" ] && ok "the project has core $L, TagsBundle $(ver se7enxweb/tagsbundle)" || no "has $(ver $C), not $L"
[ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1; }
c=0; php bin/console exponential:install $W -n > "$O/x" 2>&1 || c=$?; [ $c = 0 ] && ok "database installed, $W" || { no "database, exit $c"; err "$O/x"; exit 1; }
php bin/console assets:install --symlink --relative public > /dev/null 2>&1
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 && ok "yarn install" || { no "yarn install"; err "$O/x" 6; }
theme(){ for s in "$@"; do has package.json $s && { yarn $s > "$O/x" 2>&1 && ok "site theme: yarn $s" || { no "site theme: yarn $s"; grep -iE -A6 'error' "$O/x" | head -20 | cut -c1-240; }; break; }; done; }
admin(){ [ -e node_modules/.bin/ibexa-generate-tsconfig ] && yarn ibexa-generate-tsconfig --use-relative-paths > "$O/x" 2>&1
if has composer.json ibexa-assets; then composer ibexa-assets --no-ansi > "$O/x" 2>&1 && ok "administration: composer ibexa-assets" || { no "composer ibexa-assets"; err "$O/x" 12; }; else yarn ibexa:build > "$O/x" 2>&1 && ok "administration: yarn ibexa:build" || { no "yarn ibexa:build"; err "$O/x" 12; }; fi; }
if has composer.json ibexa-assets && ! has package.json build:prod; then admin; theme build; else theme build:prod build; admin; fi # the order of the guide of the template
F=$(command -v php-fpm$PV); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); INI=$(php -r 'echo php_ini_loaded_file();')
printf 'server { listen 8200; root %s/public; client_max_body_size 50m; location / { try_files $uri /index.php$is_args$args; } location ~ ^/index\\.php(/|$) { fastcgi_pass 127.0.0.1:9100; fastcgi_split_path_info ^(.+\\.php)(/.*)$; include /etc/nginx/fastcgi_params; fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name; fastcgi_read_timeout 120; fastcgi_buffers 16 64k; fastcgi_buffer_size 128k; internal; } }\n' "$PWD" > "$O/site"
printf 'worker_processes 2; error_log %s/ngx.log; pid %s/ngx.pid; events {} http { include /etc/nginx/mime.types; access_log off; client_body_temp_path %s/nb; proxy_temp_path %s/np; fastcgi_temp_path %s/nf; uwsgi_temp_path %s/nu; scgi_temp_path %s/ns; include %s/site; }\n' "$O" "$O" "$O" "$O" "$O" "$O" "$O" "$O" > "$O/ngx"; nginx -c "$O/ngx" || no nginx
fpm(){ printf '[global]\nerror_log=%s/fpm.log\ndaemonize=no\n[w]\nlisten=127.0.0.1:9100\npm=static\npm.max_children=4\nclear_env=no\n' "$O" > "$O/fpm"; PHP_INI_SCAN_DIR=$SC "$F" -c "$INI" -y "$O/fpm" > "$O/fpm.out" 2>&1 & s=$!; sleep 3; }
clear(){ c=0; php bin/console cache:clear > "$O/cc" 2>&1 || c=$?; [ $c = 0 ] && ok "$1" || { no "$1, exit $c"; err "$O/cc" 8; }; }
crit(){ cat var/log/prod.log 2>/dev/null | grep -cE 'CRITICAL|\.ERROR'; }
gq(){ curl -s -o "$O/gq" -w "HTTP %{http_code} " -H "Content-Type: application/json" -d '{"query":"{__typename}"}' http://127.0.0.1:8200/graphql; head -c 200 "$O/gq"; }
type(){ php "$H/type.php" "$U"; }
round(){ echo "-- pages: $1"; n=$(crit); mkdir -p "$O/pic.$2"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/round.js" http://127.0.0.1:8200 "$A" "$O/content" "$O/pic.$2" "$(type)" "$O/$K" && ok "$1" || { no "$1"; tail -3 "$O/fpm.out" "$O/ngx.log" 2>/dev/null | cut -c1-200; }; m=$(crit); [ "$n" = "$m" ] || { echo "   new error lines in the log: $((m-n))"; grep -hE 'CRITICAL|\.ERROR' var/log/prod.log | tail -n $((m-n)) | cut -c1-260 | sed -E 's/^\[[^]]*\]//' | sort | uniq -c | head -4; }; }
echo "content for the publish test: $(type)"
tables(){ echo "   database:"; echo "   $(php "$H/tables.php" "$U" "$O/rows.json")"; }; J='^ *[{]"message"|^ *$' 
clear "production container built with $L"; fpm; K=known; round "$L, without the GraphQL step" 0-no-schema; echo "   GraphQL: $(gq)"
echo "== ibexa:graphql:generate-schema, then cache:clear, as in INSTALL.md"; c=0; php bin/console ibexa:graphql:generate-schema --no-ansi > "$O/g" 2>&1 || c=$?; [ $c = 0 ] && ok "generate-schema" || { no "generate-schema, exit $c"; err "$O/g"; }; find config/graphql -name '*.yaml' | wc -l
clear "cache:clear"; kill $s; wait $s 2>/dev/null; fpm; K=known2; round "$L, before the update" 1-before; echo "   GraphQL: $(gq)"; python3 -c "import json;k=json.load(open('$O/known2'));print('   still failing:',k)"; grep -q graphql "$O/known2" && no "/graphql still fails" || ok "no failing /graphql"; tables
composer config repositories.core "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/core\",\"options\":{\"symlink\":false,\"versions\":{\"$C\":\"$N\"}}}"
echo "== composer update $C se7enxweb/tagsbundle --with-dependencies, over the built container"; c=0; composer update $C se7enxweb/tagsbundle --with-dependencies --no-progress --no-ansi > "$O/u" 2>&1 || c=$?; [ $c = 0 ] && ok "composer update" || { no "composer update, exit $c"; err "$O/u" 25; }
grep -E '^  - (Upgr|Down|Inst|Remov)|advisor|^> ' "$O/u" | grep -v 'Extracting' | sort -u | cut -c1-170; [ "$(ver $C)" = "$N" ] && ok "now core $N, TagsBundle $(ver se7enxweb/tagsbundle), doctrine-migrations $(ver se7enxweb/doctrine-migrations), Synergy $(ver se7enxweb/synergy)" || no "now $(ver $C), not $N"; diff -rq "$GITHUB_WORKSPACE/core/src" vendor/$C/src && ok "the files under test are installed" || no "other files"
clear "cache:clear in prod"; kill $s; wait $s 2>/dev/null; fpm; round "$N, after cache:clear and the restart of PHP, before any migration" 2-cleared
mig(){ c=0; php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi > "$O/m" 2>&1 || c=$?; echo "   run $1: exit $c"; grep -vE "$J" "$O/m" | cut -c1-230 | tail -n 16 | sed 's/^/   /'; [ $c = 0 ] && ok "migrations, run $1" || no "migrations, run $1, exit $c"; }
if php bin/console list ibexa:doctrine --raw --no-ansi 2>/dev/null | grep -q '^ibexa:doctrine:migrations:migrate'; then
  echo "== the migrations of the platform"; php bin/console ibexa:doctrine:migrations:status --no-ansi 2>/dev/null | grep -iE 'executed|available|new|unavail' | cut -c1-140; tables; mig 1; tables; mig 2; round "$N, after the migrations" 3-migrated
else echo "== this project has no ibexa:doctrine:migrations:migrate"; echo "   registered: $(grep -c IbexaDoctrineMigrationsBundle config/bundles.php)"; fi
if php bin/console list exponential:database --raw --no-ansi 2>/dev/null | grep -q '^exponential:database:adopt'; then echo "== exponential:database:adopt, without --apply"; c=0; php bin/console exponential:database:adopt --no-ansi > "$O/a" 2>&1 || c=$?; echo "   exit $c"; grep -vE "$J" "$O/a" | head -24 | cut -c1-220 | sed 's/^/   /'; fi
echo "== exponential:database:adopt --apply"; tables; for i in 1 2; do c=0; php bin/console exponential:database:adopt --apply --backup-exists -n --no-ansi > "$O/a" 2>&1 || c=$?; echo "   run $i: exit $c"; grep -vE "$J" "$O/a" | cut -c1-200 | tail -30 | sed 's/^/   /'; [ $c = 0 ] && ok "adopt --apply, run $i" || no "adopt --apply, run $i, exit $c"; tables; done
php "$H/tables.php" "$U" | grep -q '5 of 5' && ok "all five tables are there" || no "tables are missing"
clear "cache:clear after adopt"; kill $s; wait $s 2>/dev/null; fpm; round "$N, after adopt --apply" 4-adopted; echo "   GraphQL: $(gq)"
c=0; php bin/console exponential:reindex -n --no-ansi > "$O/i" 2>&1 || c=$?; echo "exponential:reindex: exit $c, $(grep -vE "$J" "$O/i" | tail -2 | tr '\n' ' ' | cut -c1-250)"; [ $c = 0 ] && ok "reindex" || no "reindex"
kill $s; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
