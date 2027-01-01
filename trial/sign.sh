#!/usr/bin/env bash
# sign.sh <template> <type> <admin path> <mode: all|swap>
set -u; T=$1 W=$2 A=$3 M=$4; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; ok(){ echo "PASS $1"; }; bad=0; no(){ echo "::error::FAIL $1"; bad=1; }; EXPECT=" ${5-} "; V=$(php -r 'echo PHP_MAJOR_VERSION,".",PHP_MINOR_VERSION;')
ver(){ for p in twig/twig symfony/ux-twig-component se7enxweb/design-system-twig se7enxweb/admin-ui se7enxweb/site-bundle; do echo "  $p $(composer show $p 2>/dev/null | sed -n 's/^versions *: \* *//p')"; done; }
ver; grep -E '^APP_ENV=' .env; grep -rl '<twig:ibexa' vendor/se7enxweb/*/ --include='*.twig' > "$O/tpl" 2>/dev/null; python3 - "$O/tpl" <<'Y'
import re,sys,collections
n=collections.Counter(); f=collections.Counter()
for p in open(sys.argv[1]).read().split():
    s=open(p).read(); k=len(re.findall(r'<twig:ibexa:[\w:]+(?:[^<>"]|"[^"]*"|\'[^\']*\')*(?<!/)>',s)); q=p.split('/')[2]
    if k: n[q]+=k; f[q]+=1
print('  places with <twig:ibexa:...> and content:',{q:f'{n[q]} in {f[q]} files' for q in n})
Y
[ $T != nexus ] || { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1; }
php bin/console exponential:install $W -n > "$O/x" 2>&1 && ok "database installed" || { no database; tail -6 "$O/x"; exit 1; }
printf '{"l":"admin","p":"publish"}' > "$O/who"; php bin/console assets:install --symlink --relative public > /dev/null 2>&1
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 || { no "yarn install"; tail -5 "$O/x"; }; [ -e node_modules/.bin/ibexa-generate-tsconfig ] && yarn ibexa-generate-tsconfig --use-relative-paths > "$O/x" 2>&1
yarn ibexa:build > "$O/x" 2>&1 && ok "the administration builds" || { no build; tail -12 "$O/x" | cut -c1-200; }
F=$(command -v php-fpm$V); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); INI=$(php -r 'echo php_ini_loaded_file();')
printf 'server { listen 8200; root %s/public; client_max_body_size 50m; location / { try_files $uri /index.php$is_args$args; } location ~ ^/index\\.php(/|$) { fastcgi_pass 127.0.0.1:9100; fastcgi_split_path_info ^(.+\\.php)(/.*)$; include /etc/nginx/fastcgi_params; fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name; fastcgi_read_timeout 120; fastcgi_buffers 16 64k; fastcgi_buffer_size 128k; internal; } }\n' "$PWD" > "$O/site"
printf 'worker_processes 2; error_log %s/ngx.log; pid %s/ngx.pid; events {} http { include /etc/nginx/mime.types; access_log off; client_body_temp_path %s/nb; proxy_temp_path %s/np; fastcgi_temp_path %s/nf; uwsgi_temp_path %s/nu; scgi_temp_path %s/ns; include %s/site; }\n' "$O" "$O" "$O" "$O" "$O" "$O" "$O" "$O" > "$O/ngx"
nginx -c "$O/ngx" && ok "nginx" || no nginx
run(){ # <name> <env> <server: fpm|php> [login]
 echo "== $1 (APP_ENV=$2, $3)"; export APP_ENV=$2; php bin/console cache:clear > "$O/cc" 2>&1 || { no "cache"; tail -5 "$O/cc"; }; [ $2 = prod ] && export APP_DEBUG=0 || export APP_DEBUG=1; php "$H/debug.php" 2>&1 | tail -1 | cut -c1-200; mkdir -p "$O/pic.$1"; u=http://127.0.0.1:8200
 if [ $3 = fpm ]; then printf '[global]\nerror_log=%s/fpm.log\ndaemonize=no\n[w]\nlisten=127.0.0.1:9100\npm=static\npm.max_children=4\nclear_env=no\n' "$O" > "$O/fpm"; PHP_INI_SCAN_DIR=$SC "$F" -c "$INI" -y "$O/fpm" > "$O/fpm.out" 2>&1 & s=$!
 else u=http://127.0.0.1:8201; PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:8201 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; fi; sleep 3
 curl -s -o /dev/null $u$A/login; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/pages.js" $u "$O/who" "$O/pic.$1" "$A" ${4-}; c=$?; if [ $c = 0 ]; then case "$EXPECT" in *" $1 "*) no "$1: the expected fault did not appear";; *) ok "$1: sign-in and pages in order";; esac; elif [ $c = 3 ]; then case "$EXPECT" in *" $1 "*) echo "EXPECTED FAULT $1";; *) no "$1: pieces before the page";; esac; else no "$1: the check itself failed ($c)"; fi; { tail -3 "$O/fpm.out" "$O/ngx.log" 2>/dev/null | cut -c1-200; }
 python3 - "var/cache/$2" <<'Y'
import os,re,sys
n=0
for d,_,fs in os.walk(sys.argv[1]):
    if '/twig' not in d: continue
    for f in fs:
        s=open(os.path.join(d,f),errors='replace').read()
        if re.search(r'admin/account/login/index\.html\.twig',s[:600]): print('  compiled sign-in page:',re.findall(r' extends (\S+)',s)[:1],'->display( with a component:',len(re.findall(r'->display\(\$embeddedContext',s)),'| yield from a component:',len(re.findall(r'yield from \$this->load[^;]*\$embeddedContext',s)))
Y
 kill $s; wait $s 2>/dev/null; unset APP_DEBUG; }
if [ $M = all ]; then run dev-fpm dev fpm; run prod-fpm prod fpm; [ $T != legacy4 ] || run dev-php dev php; D=vendor/se7enxweb/site-bundle/bundle/Templating/Twig/DebugTemplate.php; [ ! -f $D ] && echo "no site-bundle here, so nothing to change" || { cat "$H/DebugTemplate.php" > $D; run dev-fpm-with-the-change dev fpm; }
else cat composer.lock > "$O/lock"; cat composer.json > "$O/json"; run as-locked dev fpm login
 swap(){ echo "=== only $1 is changed, to $2"; cat "$O/lock" > composer.lock; cat "$O/json" > composer.json; composer update "$1" --with "$1:$2" --no-progress --no-ansi > "$O/u" 2>&1 && grep -E '^  - (Down|Up)gr' "$O/u" | sort -u || { echo "NOT POSSIBLE"; grep -vE '^ *$' "$O/u" | tail -8 | cut -c1-260; return; }; run "swap-$(basename $1)" dev fpm login; }
 swap twig/twig '<3.32.1'; swap symfony/ux-twig-component '<2.36.5'; swap se7enxweb/design-system-twig 6.0.0.1
 cat "$O/lock" > composer.lock; cat "$O/json" > composer.json; composer install --no-progress --no-ansi > "$O/u" 2>&1; echo "=== only the class DebugTemplate of site-bundle is changed"; cat "$H/DebugTemplate.php" > vendor/se7enxweb/site-bundle/bundle/Templating/Twig/DebugTemplate.php; run swap-class dev fpm login; fi
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
