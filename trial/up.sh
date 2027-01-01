#!/usr/bin/env bash
# up.sh <template> <version> <last tag> <next version> <own requirement or -> <install type> <admin path> <table: yes|no>
set -u; T=$1 V=$2 L=$3 N=$4 Q=$5 W=$6 A=$7 TB=$8; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; S=se7enxweb/site-bundle; PV=$(php -r 'echo PHP_MAJOR_VERSION,".",PHP_MINOR_VERSION;')
err(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)' | tail -"${2:-15}" | cut -c1-300; }
ver(){ composer show $S 2>/dev/null | sed -n 's/^versions *: \* *//p'; }
has(){ python3 -c "import json,sys;sys.exit(0 if '$2' in json.load(open('$1')).get('scripts',{}) else 1)" 2>/dev/null; }
git -C "$GITHUB_WORKSPACE/sb" log -1 --format='site-bundle under test: %H %s'
c=0; composer create-project se7enxweb/$T:$V p --no-progress --no-ansi > "$O/c" 2>&1 || c=$?; [ $c = 0 ] && ok "create-project $T $V" || { no "create-project, exit $c"; err "$O/c" 25; exit 1; }; cd p
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
echo "site-bundle in the released project: $(ver)"
if [ "$Q" != - ]; then c=0; { composer require "$S:$Q" --no-update --no-ansi && composer update $S --with "$S:$L" --with-all-dependencies --no-progress --no-ansi; } > "$O/r" 2>&1 || c=$?; grep -E "^  - (Upgr|Down|Inst|Remov)" "$O/r" | grep -v Extracting | sort -u | cut -c1-150; [ $c = 0 ] && ok "Composer accepts $S $Q in this project" || { no "composer require $Q, exit $c"; err "$O/r" 25; [ -n "$(ver)" ] && [ "$(ver)" = "$L" ] || exit 1; }
elif [ "$(ver)" != "$L" ]; then c=0; composer update $S --with "$S:$L" --no-progress --no-ansi > "$O/r" 2>&1 || c=$?; [ $c = 0 ] && ok "first to the last release $L" || { no "to $L, exit $c"; err "$O/r" 25; exit 1; }; fi
[ "$(ver)" = "$L" ] && ok "the project has the last release, $L" || no "has $(ver), not $L"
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
crit(){ grep -hcE 'CRITICAL' var/log/$APP_ENV.log 2>/dev/null || true; }
round(){ echo "-- pages: $1"; n=$(crit); mkdir -p "$O/pic.$2"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/round.js" http://127.0.0.1:8200 "$A" "$O/content" "$O/pic.$2" && ok "$1" || { no "$1"; tail -3 "$O/fpm.out" "$O/ngx.log" 2>/dev/null | cut -c1-200; }; m=$(crit); [ "${n:-0}" = "${m:-0}" ] || { echo "   new critical lines in the log: $((${m:-0}-${n:-0}))"; grep -h CRITICAL var/log/$APP_ENV.log | tail -2 | cut -c1-400; }; }
box(){ stat -c '%y' var/cache/prod/*Container.php 2>/dev/null | tail -1 | cut -c1-19; }
clear "production container built with $L"; fpm; round "prod, $L, before the update" 1-before; echo "container of $(box)"
composer config repositories.sb "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/sb\",\"options\":{\"symlink\":false,\"versions\":{\"$S\":\"$N\"}}}"
echo "== composer update $S, over the built container, with the scripts of the project"; c=0; composer update $S --no-progress --no-ansi > "$O/u" 2>&1 || c=$?; [ $c = 0 ] && ok "composer update" || { no "composer update, exit $c"; err "$O/u" 25; }
grep -E '^  - (Upgr|Down|Inst|Remov)|advisor|Executing script|^> ' "$O/u" | grep -v 'Extracting' | sort -u | cut -c1-170; [ "$(ver)" = "$N" ] && ok "now $N" || no "now $(ver), not $N"; diff -rq "$GITHUB_WORKSPACE/sb/bundle" vendor/$S/bundle && ok "the files under test are installed" || no "other files"
echo "container of $(box)"; round "prod, $N, after composer update, before cache:clear" 2-updated; clear "cache:clear in prod"; round "prod, $N, after cache:clear" 3-cleared
if [ "$TB" = yes ]; then sql(){ php -r '$d=new PDO("sqlite:".getcwd()."/var/data.db"); $q=$d->query("SELECT name FROM sqlite_master WHERE name=\"nguser_setting\""); echo $q->fetch()?$d->query("SELECT count(*) FROM nguser_setting")->fetchColumn()." rows":"no table";'; }
 echo "== table nguser_setting: $(sql)"; [ "$(sql)" = "no table" ] || { php -r '$d=new PDO("sqlite:".getcwd()."/var/data.db"); $d->exec("ALTER TABLE nguser_setting RENAME TO put_away_by_the_trial");'; echo "the demo brought it; put away for this check, as in a project without the demo: $(sql)"; }
 php bin/console ngsite:database:create-tables --dump-sql 2>&1 | grep -vE '^ *$' | head -6 | cut -c1-200; [ "$(sql)" = "no table" ] && ok "--dump-sql changes nothing" || no "--dump-sql changed something"
 for i in 1 2; do c=0; php bin/console ngsite:database:create-tables > "$O/t" 2>&1 || c=$?; r=$(sql); echo "run $i: exit $c, $r: $(grep -vE '^ *$' "$O/t" | tail -2 | tr '\n' ' ' | cut -c1-200)"; [ $c = 0 ] && [ "$r" != "no table" ] && [ "${r0:-$r}" = "$r" ] && ok "create-tables, run $i" || no "create-tables, run $i"; r0=$r; done; round "prod, $N, with the table" 4-table; fi
kill $s; wait $s 2>/dev/null; export APP_ENV=dev APP_DEBUG=1; theme build:dev; clear "cache:clear in dev"; fpm; round "dev, $N" 5-dev; kill $s
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
