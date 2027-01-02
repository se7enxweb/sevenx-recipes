#!/usr/bin/env bash
# run.sh <template> <version>: the new step of the installation tests without and with the corrected recipe, and what a syntax error shows
set -u; T=$1 V=$2; W=$GITHUB_WORKSPACE; cd "$W"; export COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; php -v | head -1; bad=0
me=https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/first-page-trial-2027-01-02/index.json
sed -i "s#https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/master/index.json#$me#" package/composer.json; grep -c first-page-trial package/composer.json
n=$(jq -r .name package/composer.json); r=$(jq -nc --arg url "$W/package" --arg n "$n" --arg v "$V" '{type: "path", url: $url, options: {symlink: false, versions: {($n): $v}}}')
composer create-project "$n" project "$V" --repository="$r" --no-progress > c.txt 2>&1; echo "create-project: exit $?"; grep -E 'Configuring se7enxweb/synergy|advisor' c.txt; cd project || { tail -30 ../c.txt; exit 1; }
for f in bin/console public/index.php src/Kernel.php; do cmp "$f" "$W/trial/se7enxweb/synergy/5.4/$f" && echo "$f comes from the corrected recipe" || bad=1; done; ls -l bin/console | cut -c1-10
{ echo APP_ENV=prod; echo APP_DEBUG=0; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo SEARCH_ENGINE=legacy; } > .env.local
q(){ c=0; "$@" > x.txt 2>&1 || c=$?; echo "== $*: exit $c"; [ $c = 0 ] || { bad=1; tail -15 x.txt | cut -c1-250; }; }
q php bin/console exponential:install --no-interaction exponential-oss; q php bin/console assets:install --symlink --relative public
[ $T = legacy ] && { q php bin/console ezpublish:legacy:assets_install --symlink --relative public; q php bin/console ezpublish:legacybundles:install_extensions --relative; q php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php; }
corepack enable; q yarn install --non-interactive --network-timeout 600000; for s in ibexa:build build; do jq -e ".scripts[\"$s\"]" package.json > /dev/null && q yarn $s; done
export APP_ENV=dev APP_DEBUG=1; mkdir -p keep; for f in bin/console public/index.php src/Kernel.php; do mkdir -p keep/$(dirname $f); cp $f keep/$f; done
step(){ echo "#### $1"; c=0; bash -e "$W/trial/first/step84.sh" > s.txt 2>&1 || c=$?; grep -vE '^<|^ *$' s.txt | cut -c1-200 | head -14; echo "the step ends with $c"; [ $c = $2 ] || { bad=1; echo "::error::$1: expected $2"; }; }
cp -r "$W/trial/first/before/." .; step "the files as they are now" 1; cp -r keep/. .; step "the corrected files" 0
# what a syntax error shows, with php.ini-development
ini="-c /usr/lib/php/8.4/php.ini-development -d memory_limit=-1 -d date.timezone=UTC"; first=$(php -r 'echo current(require "vendor/composer/autoload_files.php");'); port=8100
see(){ port=$((port+1)); : > e.log; php $ini -d error_log=$PWD/e.log -S 127.0.0.1:$port -t public > /dev/null 2>&1 & s=$!; sleep 2; code=$(curl -s -o e.html -w '%{http_code}' http://127.0.0.1:$port/); kill $s
  echo "$1 | $2 | page: HTTP $code, $(stat -c %s e.html) bytes, message in it: $(grep -qi 'syntax error' e.html && echo yes || echo no) | log of PHP: $(grep -qi 'syntax error' e.log && echo yes || echo no)"
  php $ini bin/console about > e.out 2> e.err; echo "   console without error_log: exit $?, output $(grep -qi 'syntax error' e.out && echo yes || echo no), stderr $(grep -qi 'syntax error' e.err && echo yes || echo no)"; }
for v in now corrected; do [ $v = now ] && cp -r "$W/trial/first/before/." . || cp -r keep/. .
  for f in public/index.php src/Kernel.php "$first"; do cp "$f" e.keep; echo 'this is ( not PHP' >> "$f"; see "$v" "${f#$PWD/}"; cp e.keep "$f"; done; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
