#!/usr/bin/env bash
# nx.sh lock|new|update <database>: Nexus 1.3 with the packages of 1.3.0.22
set -u; MODE=$1 DB=${2:-sqlite}; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; W=$GITHUB_WORKSPACE; mkdir -p "$O" "$W/out"; bad=0; A=/adminui
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; PV=$(php -r 'echo PHP_MAJOR_VERSION,".",PHP_MINOR_VERSION;')
err(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)' | tail -"${2:-15}" | cut -c1-300; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; err "$O/x" 25; }; }
packs(){ grep -E '^  - (Upgr|Down|Inst|Remov)|advisor|Configuring|Unconfiguring|ecipe|rename|WARN' "$O/x" | grep -v Extracting | sort -u | cut -c1-170; }
has(){ python3 -c "import json,sys;sys.exit(0 if '$2' in json.load(open('$1')).get('scripts',{}) else 1)" 2>/dev/null; }
changed(){ echo "-- files of the project that changed:"; git add -A -- . ':!vendor' > /dev/null 2>&1; git diff --cached --stat -- . ':!composer.lock' | tail -20; git diff --cached -- config symfony.lock composer.json .env templates | grep -E '^[-+@]|^diff' | cut -c1-170 | head -150; }
start(){ git init -q . 2>/dev/null; git config user.email t@example.com; git config user.name t; git add -A -- . ':!vendor' > /dev/null 2>&1; git commit -qm start; }
ALL="se7enxweb/ibexa-site-api se7enxweb/site-bundle se7enxweb/sevenx_exponential_platform_v5_database_translator"
if [ $MODE = lock ]; then
  cd "$W/nexus"; run composer install --no-progress --no-ansi --no-scripts; must "install of 1.3.0.x"; git add -A -- . ':!vendor' ; git commit -qm start 2>/dev/null
  run composer require 'se7enxweb/layouts-core:~2.0.3' --no-update --no-ansi; must "require"; run composer update se7enxweb/layouts-core netgen/layouts-core $ALL --minimal-changes --with-dependencies --no-scripts --no-progress --no-ansi; must "update for the lock"; packs; changed
  run composer validate --no-check-publish; must validate; run composer audit --locked --no-ansi; err "$O/x" 12; \cp composer.json composer.lock symfony.lock "$W/out/"; echo "RESULT $bad"; exit $bad
fi
case $DB in mysql) U='mysql://root:root@127.0.0.1:3306/exponential?serverVersion=8.4.0&charset=utf8mb4';; postgresql) U='postgresql://exponential:exponential@127.0.0.1:5432/exponential?serverVersion=16&charset=utf8';; *) U='sqlite:///%kernel.project_dir%/var/data.db';; esac
if [ $MODE = new ]; then mkdir p; git -C "$W/nexus" archive HEAD | tar -x -C p; \cp "$W"/out/* p/; cd p; start; run composer install --no-progress --no-ansi; must "composer install with the new lock"; changed
else run composer create-project se7enxweb/exponential-platform-nexus:1.3.0.21 p --no-progress --no-ansi; must "create-project 1.3.0.21"; cd p; start; fi
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$U\""; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
run php bin/console exponential:install exponential-media -n; must "database installed"; php bin/console assets:install --symlink --relative public > /dev/null 2>&1
run yarn install --non-interactive --network-timeout 600000; must "yarn install"
theme(){ for s in "$@"; do has package.json $s && { yarn $s > "$O/x" 2>&1 && ok "site theme: yarn $s" || { no "site theme: yarn $s"; grep -iE -A6 'error' "$O/x" | head -20 | cut -c1-240; }; break; }; done; }
admin(){ [ -e node_modules/.bin/ibexa-generate-tsconfig ] && yarn ibexa-generate-tsconfig --use-relative-paths > "$O/x" 2>&1
if has composer.json ibexa-assets; then composer ibexa-assets --no-ansi > "$O/x" 2>&1 && ok "administration: composer ibexa-assets" || { no "composer ibexa-assets"; err "$O/x" 12; }; else yarn ibexa:build > "$O/x" 2>&1 && ok "administration: yarn ibexa:build" || { no "yarn ibexa:build"; err "$O/x" 12; }; fi; }
if has composer.json ibexa-assets && ! has package.json build:prod; then admin; theme build; else theme build:prod build; admin; fi # the order of the guide of the template
if has composer.json ibexa-assets && ! has package.json build:prod; then admin; theme build; else theme build:prod build; admin; fi
F=$(command -v php-fpm$PV); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); INI=$(php -r 'echo php_ini_loaded_file();')
printf 'server { listen 8200; root %s/public; client_max_body_size 50m; location / { try_files $uri /index.php$is_args$args; } location ~ ^/index\\.php(/|$) { fastcgi_pass 127.0.0.1:9100; fastcgi_split_path_info ^(.+\\.php)(/.*)$; include /etc/nginx/fastcgi_params; fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name; fastcgi_read_timeout 120; fastcgi_buffers 16 64k; fastcgi_buffer_size 128k; internal; } }\n' "$PWD" > "$O/site"
printf 'worker_processes 2; error_log %s/ngx.log; pid %s/ngx.pid; events {} http { include /etc/nginx/mime.types; access_log off; client_body_temp_path %s/nb; proxy_temp_path %s/np; fastcgi_temp_path %s/nf; uwsgi_temp_path %s/nu; scgi_temp_path %s/ns; include %s/site; }\n' "$O" "$O" "$O" "$O" "$O" "$O" "$O" "$O" > "$O/ngx"; nginx -c "$O/ngx" || no nginx
fpm(){ printf '[global]\nerror_log=%s/fpm.log\ndaemonize=no\n[w]\nlisten=127.0.0.1:9100\npm=static\npm.max_children=4\nclear_env=no\n' "$O" > "$O/fpm"; PHP_INI_SCAN_DIR=$SC "$F" -c "$INI" -y "$O/fpm" > "$O/fpm.out" 2>&1 & s=$!; sleep 3; }
clear(){ c=0; php bin/console cache:clear > "$O/cc" 2>&1 || c=$?; [ $c = 0 ] && ok "$1" || { no "$1, exit $c"; err "$O/cc" 8; }; }
crit(){ cat var/log/prod.log 2>/dev/null | grep -cE 'CRITICAL|\.ERROR'; }
type(){ php "$H/type.php" "$U"; }
round(){ echo "-- pages: $1"; n=$(crit); mkdir -p "$O/pic.$2"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/round.js" http://127.0.0.1:8200 "$A" "$O/content" "$O/pic.$2" "$(type)" "$O/$K" && ok "$1" || { no "$1"; tail -3 "$O/fpm.out" "$O/ngx.log" 2>/dev/null | cut -c1-200; }; m=$(crit); [ "$n" = "$m" ] || { echo "   new error lines in the log: $((m-n))"; grep -hE 'CRITICAL|\.ERROR' var/log/prod.log | tail -n $((m-n)) | cut -c1-260 | sed -E 's/^\[[^]]*\]//' | sort | uniq -c | head -4; }; }
K=known; vers(){ for p in se7enxweb/layouts-core netgen/layouts-core $ALL; do echo "   $p $(composer show $p 2>/dev/null | sed -n 's/^versions *: //p') $(python3 -I -c "import json;print([x['source']['reference'][:8] for x in json.load(open('composer.lock'))['packages'] if x['name']=='$p'])")"; done; }
clear "cache:clear"; vers; fpm; round "$MODE, $DB, at the start" 1-start
layouts(){ L=$(curl -s http://127.0.0.1:8200/ | grep -o 'ngl-block' | wc -l); [ "$L" -gt 0 ] && ok "front page with $L blocks of the layouts" || no "no layout blocks"; echo "   bundles: $(grep -cE 'NetgenLayouts(Admin)?Bundle::class' config/bundles.php) of 2; routes: $(ls config/routes | grep -c netgen_layouts) files"; for x in "" /layouts; do :; done; php bin/console debug:router 2>/dev/null | grep -c nglayouts; }; layouts
if [ $MODE = update ]; then
  echo "#### step 1: without the change of the Layouts package"; run composer update $ALL --with-dependencies --no-progress --no-ansi; must "composer update"; packs; changed; git commit -qm one; vers
  clear "cache:clear"; kill $s; wait $s 2>/dev/null; fpm; round "after step 1" 2-one; layouts
  if [ $DB = sqlite ]; then echo "#### step 2a: the entry netgen/layouts-core taken out of symfony.lock first"
    python3 -I -c "import json;d=json.load(open('symfony.lock'));d.pop('netgen/layouts-core');open('symfony.lock','w').write(json.dumps(d,indent=4)+chr(10))"; git add symfony.lock; git commit -qm entry
    run composer require 'se7enxweb/layouts-core:~2.0.3' --with-dependencies --no-progress --no-ansi; must "composer require"; packs; changed; vers
  else echo "#### step 2b: composer require, then the files back from git"
    run composer require 'se7enxweb/layouts-core:~2.0.3' --with-dependencies --no-progress --no-ansi; [ $c != 0 ] && ok "composer require ends with an error, as expected" || no "composer require without an error"; vers
    run git checkout HEAD -- config/bundles.php config/routes/netgen_layouts.yaml; must "files back from git"; changed; clear "cache:clear with the files from git"; layouts
    echo "#### step 2c: the same error again, put right by hand"; \cp config/bundles.php "$O/good.php"; \cp config/routes/netgen_layouts.yaml "$O/good.yaml"
    python3 -I "$H/hand.py" break; php bin/console cache:clear > "$O/x" 2>&1 && no "no error without the bundles" || { ok "HTTP 500 state again"; grep -m1 'is not registered' "$O/x"; }
    python3 -I "$H/hand.py" repair; tail -6 config/bundles.php; cat config/routes/netgen_layouts.yaml; cmp config/routes/netgen_layouts.yaml "$O/good.yaml" && ok "route file as before"
  fi
  git add -A -- . ':!vendor'; git commit -qm two
  clear "cache:clear"; kill $s; wait $s 2>/dev/null; fpm; round "after step 2" 3-two; layouts
  echo "#### step 3: a normal composer update afterwards"; run composer update --no-progress --no-ansi; must "composer update"; packs | head -60; git add -A -- . ':!vendor'; git diff --cached -- config/bundles.php config/routes symfony.lock | cut -c1-170 | head -60
  grep -q 'TwigComponentBundle::class' config/bundles.php && [ "$(grep -cE 'NetgenLayouts(Admin)?Bundle::class' config/bundles.php)" = 2 ] && [ -f config/routes/netgen_layouts.yaml ] && ok "three bundles and the route file still there" || no "bundles or route file missing"; vers
  clear "cache:clear"; kill $s; wait $s 2>/dev/null; fpm; round "after step 3" 4-three; layouts
fi
kill $s; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
