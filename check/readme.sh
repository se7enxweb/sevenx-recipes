#!/usr/bin/env bash
# readme.sh <version> <README of the branch>: the published version with the commands of the corrected quick start, one by one
set -u; V=$1 R=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; cd "$HOME/plain" || exit 1; bad=0
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 COREPACK_ENABLE_DOWNLOAD_PROMPT=0 "$@" < /dev/null; }
php -v | head -1; node -v; E composer create-project se7enxweb/exponential-platform-nexus:$V nexus > "$O/x" 2>&1; echo "create-project $V: exit $?"; grep -E '^Installing se7enxweb/exponential-platform|No security' "$O/x"; cd nexus || exit 1
python3 -I "$H/block.py" "$R" > "$O/block"; echo "---- the commands:"; cat "$O/block"; echo ----
while IFS= read -r l <&3; do
  case $l in source*nvm*|symfony\ server*) echo "-- replaced: $l"; continue;; chown*) echo "-- left out (user of the web server): $l"; continue;; esac
  c=0; E bash -c "$l" > "$O/x" 2>&1 || c=$?; echo "== $l: exit $c"; [ $c = 0 ] || { echo "::error::FAIL $l"; bad=1; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -25 | cut -c1-250; }
  case $l in sed*) grep -nE '^(# )?DATABASE_URL' .env.local | cut -c1-70; sed -i "s/^APP_SECRET=.*/APP_SECRET=$(openssl rand -hex 32)/" .env.local;; esac
done 3< "$O/block"
# the first request after cache:clear, as the README says it (symfony server:start) and with the small server of PHP
symfony version 2>&1 | head -1
look(){ echo "#### first request, $1"; for i in 1 2; do s=$(curl -s -L -o "$O/p$i" -w '%{http_code}' "$2/"); echo "request $i: $s, $(stat -c %s "$O/p$i") bytes, complete: $(grep -c '</html>' "$O/p$i")"; done; python3 -I -c "import re,sys;t=open(sys.argv[1],errors='replace').read();print(re.sub(r'\\s+',' ',re.sub(r'<(script|style).*?</\\1>|<[^>]+>',' ',t,flags=re.S))[:1200]);print('--- its end:',t[-400:])" "$O/p1"; }
cp .env.local "$O/env.local"; E php bin/console cache:clear > /dev/null 2>&1; E symfony server:start -d --no-tls --port=8001 > "$O/x" 2>&1; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -iE 'PHP|listen' | head -4; sleep 3; look "symfony server:start" http://127.0.0.1:8001; E symfony server:log --no-follow 2>/dev/null | grep -iE 'warning|deprec|error|critical' | head -8 | cut -c1-400; E symfony server:stop > /dev/null 2>&1
E php bin/console cache:clear > /dev/null 2>&1; E php -S 127.0.0.1:8002 -t public > "$O/s2" 2>&1 & sleep 3; look "php -S" http://127.0.0.1:8002; grep -vE 'Accepted|Closing|\[200\]' "$O/s2" | head -12 | cut -c1-400
echo "#### who raises the messages"; C() { ls -l --time-style=full-iso var/cache/dev/*Container.php var/cache/dev/*Container.php.meta 2>/dev/null | awk '{print $7,$9,$5}'; }
E php bin/console cache:clear > /dev/null 2>&1; C; E NOTE="$O/note" php -d auto_prepend_file="$H/prepend.php" -S 127.0.0.1:8003 -t public > /dev/null 2>&1 & sleep 3; curl -s -o /dev/null http://127.0.0.1:8003/; C; sed 's#/home/runner/plain/nexus/##g' "$O/note" | cut -c1-210 | head -70
echo "#### who sets the level"; grep -rnE '(^|[^a-zA-Z_>:$])(error_reporting *\\([^)]|ini_set\\( *.(display_errors|error_reporting))' vendor ezpublish_legacy/kernel ezpublish_legacy/lib ezpublish_legacy/autoload* ezpublish_legacy/index.php src public config --include=*.php 2>/dev/null | grep -viE '/tests?/|phpunit|/Resources/bin|symfony/Component/(Process|Console|Dotenv)' | cut -c1-190 | head -45; grep -n 'error_handler' vendor/autoload_runtime.php
echo "#### newer than the container"; E php bin/console cache:clear > /dev/null 2>&1; K=$(ls var/cache/dev/*Container.php | head -1); find . -path ./node_modules -prune -o -newer "$K" -type f -print 2>/dev/null | grep -v '^./var/cache' | head -10
php -i | grep -E '^(display_errors|output_buffering|error_reporting|opcache.enable)'; ls /usr/sbin/php-fpm* /usr/bin/php-cgi* 2>/dev/null | tr '\n' ' '
ls var/*.db; E php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & sleep 3
for p in / / /adminui/ /legacy_admin/user/login; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); echo "$p $s"; python3 -I "$H/text.py" "$O/page" | head -3 | cut -c1-300; [ "$s" = 200 ] && grep -q '</html>' "$O/page" || { echo "::error::FAIL $p $s"; bad=1; }; done
for f in $(curl -s http://127.0.0.1:8080/ | grep -oE '(href|src)="/[^"]+\.(css|js)[^"]*"' | cut -d'"' -f2 | sort -u); do s=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8080$f"); [ "$s" = 200 ] || { echo "::error::FAIL $f $s"; bad=1; }; done; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
