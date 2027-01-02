#!/usr/bin/env bash
# clicks.sh <version of Legacy> <admin-ui>: new project, the button for translations with real clicks, as published and with the option passed on
set -u; V=$1 U=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/pic"; for v in $(env | grep -oE '^(COMPOSER|APP|SYMFONY)_[A-Z_]*'); do unset $v; done
run(){ t=$1; shift; "$@" > "$O/x" 2>&1 && echo "PASS $t" || { echo "::error::FAIL $t"; grep -vE '^ *$|^  - ' "$O/x" | tail -25 | cut -c1-400; return 1; }; }
command -v yarn > /dev/null || npm install -g yarn > /dev/null 2>&1; run "create-project $V" composer create-project se7enxweb/exponential-platform-legacy:$V p -n --no-progress --no-ansi; [ -f p/vendor/autoload.php ] || exit 1; cd p; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
[ -f bin/install-legacy-links ] && php bin/install-legacy-links > /dev/null 2>&1; composer show 2>/dev/null | grep -E '/(admin-ui|content-forms|site-bundle) ' | cut -c1-100
composer show se7enxweb/admin-ui 2>/dev/null | grep -q "$U" || run "admin-ui $U" composer require -n -W "se7enxweb/admin-ui:$U" --no-progress --no-ansi; composer show se7enxweb/admin-ui | grep versions
case $V in v6*) run 'site-bundle with the sign-in button inside the form' composer require -n -W 'se7enxweb/site-bundle:^6.0.4' --no-progress --no-ansi; composer show se7enxweb/site-bundle | grep versions;; esac
if php bin/console list --raw 2>/dev/null | grep -q '^exponential:install'; then run database php bin/console exponential:install exponential-oss -n; else run database php bin/console ezplatform:install clean -n; fi
run "yarn install" yarn install --non-interactive --network-timeout 600000; run assets:install php bin/console assets:install --symlink --relative public; run cache:clear php bin/console cache:clear
if grep -q '"ibexa-assets"' composer.json; then run ibexa-assets composer ibexa-assets; elif yarn run 2>/dev/null | grep -q ibexa:build; then run ibexa:build yarn ibexa:build; else run "yarn ez" yarn ez; fi; grep -q '"build"' package.json && { yarn build > "$O/x" 2>&1 || echo "   the theme of the site does not build here"; }
PHP_CLI_SERVER_WORKERS=4 ENTRY=index.php php -S 127.0.0.1:8300 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3
mapfile -t ids < <(php "$H/trans.php" new 8); echo "contents: ${ids[*]}"; k=0
go(){ echo "== $1: autosave $(php "$H/trans.php" autosave $2), base language $3"; NODE_PATH=$RUNNER_TEMP/pw/node_modules "$NODE24" "$H/click.js" http://127.0.0.1:8300 /admin "$O/pic" "${ids[$k]}" $3 "$1"; c=$?; echo "   result $c, $(php "$H/trans.php" show ${ids[$k]%/*})"; [ $c = 0 ] || grep -ahE 'request.CRITICAL' var/log/*.log 2>/dev/null | tail -1 | cut -c1-420; k=$((k+1)); }
go 1-on-base on yes; go 2-on-nobase on no; go 3-off-base off yes; go 4-off-nobase off no; go 5-typed on typed
T(){ case $V in v4*) return;; esac; echo "== test $1"; php "$O/../phpunit.phar" --bootstrap vendor/autoload.php "$H/ContentTranslateViewFilterTest.php" 2>&1 | tail -22 | cut -c1-260; }
curl -sSLf -o "$O/../phpunit.phar" https://phar.phpunit.de/phpunit-11.phar; T 'as published'
F=vendor/se7enxweb/admin-ui/src/lib/View/Filter/ContentTranslateViewFilter.php; sed -i "s/^\( *\)'contentUpdateStruct' => \$contentUpdate,/&\n\1'struct' => \$contentUpdate,/" $F; echo "== with the option passed on"; grep -n "truct' =>" $F; php -l $F; T 'with the option'; run cache:clear php bin/console cache:clear
go 6-fixed-off-base off yes; go 7-fixed-off-nobase off no; go 8-fixed-typed on typed; kill $s
