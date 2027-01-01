#!/usr/bin/env bash
# icons.sh <head of the template's pull request> <version name for site-bundle>: icons of the administration before and after
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
c=0; php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 || c=$?; [ $c = 0 ] && ok "database installed" || { no database; tail -5 "$O/x"; exit 1; }
php "$H/user.php" "$O/who"
round(){ echo "== $1"; mv var/cache "$O/cache.$1" 2>/dev/null; php bin/console assets:install --symlink --relative public > /dev/null 2>&1; yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 || no "yarn install"; [ -e node_modules/.bin/ibexa-generate-tsconfig ] && { yarn ibexa-generate-tsconfig --use-relative-paths > "$O/ts" 2>&1 && ok "tsconfig" || { no tsconfig; tail -5 "$O/ts"; }; }; c=0; yarn ibexa:build > "$O/b.$1" 2>&1 || c=$?; [ $c = 0 ] && ok "$1: the administration builds" || { no "$1: build"; tail -20 "$O/b.$1" | cut -c1-200; }
 for s in site admin; do for k in assets.default_icon_set assets.icon_sets; do echo "  $s, $k: $(php bin/console ibexa:debug:config-resolver $k --siteaccess=$s --json 2>&1 | tr -d '\n ' | cut -c1-260)"; done; done
 PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:$2 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; mkdir -p "$O/pic.$1"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/icons.js" http://127.0.0.1:$2 "$O/who" "$O/pic.$1" && ok "$1: pages open" || { no "$1: pages"; tail -8 "$O/srv" | cut -c1-240; grep -hE "CRITICAL|ERROR|WARNING" var/log/*.log | tail -4 | cut -c1-500; }; kill $s; }
echo "ibexa_icons used in the template: $(git grep -n 'ibexa_icons' -- . ':!config/packages/ibexa.yaml' | wc -l)"
D=vendor/se7enxweb/site-bundle/bundle/Templating/Twig/DebugTemplate.php; cat ../sb/bundle/Templating/Twig/DebugTemplate.php > $D; echo "before: the released packages, only the class DebugTemplate is the new one, so that the sign-in works"
round before 8101
git fetch -q --depth 1 origin "$1" && git checkout -q FETCH_HEAD -- config composer.lock && ok "the files of the pull request" || no "fetch"
composer install --no-progress --no-ansi > "$O/i" 2>&1 && ok "composer install" || { no "composer install"; tail -15 "$O/i"; }; grep -E '^  - Upgr|advisor' "$O/i" | sort -u
composer config repositories.sb "{\"type\":\"path\",\"url\":\"../sb\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/site-bundle\":\"$2\"}}}"
composer update se7enxweb/site-bundle --no-progress --no-ansi > "$O/u" 2>&1 && ok "composer update of site-bundle" || { no "composer update"; tail -20 "$O/u"; }; grep -E '^  - Upgr|advisor' "$O/u" | sort -u
cmp ../sb/bundle/Resources/config/ezrichtext.yaml vendor/se7enxweb/site-bundle/bundle/Resources/config/ezrichtext.yaml && ok "site-bundle with the change" || no "another site-bundle"
cmp ../sb/bundle/Templating/Twig/DebugTemplate.php $D && ok "DebugTemplate of the pull request"
round after 8102
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
