#!/usr/bin/env bash
# assets.sh: the administration with admin-ui-assets of the lock file, then with the newest release
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; A=vendor/se7enxweb/admin-ui-assets
c=0; php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 || c=$?; [ $c = 0 ] && ok "database installed" || { no database; exit 1; }
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 || { no "yarn install"; tail -5 "$O/x"; }
php "$H/user.php" "$O/who"
round(){ php bin/console assets:install --symlink --relative public > /dev/null 2>&1; c=0; yarn ibexa:build > "$O/b.$1" 2>&1 || c=$?; echo "yarn ibexa:build exit $c"; grep -iE 'compiled|warning|error' "$O/b.$1" | sort | uniq -c | head -6 | cut -c1-160
 [ $c = 0 ] && ok "$1: the administration builds" || { no "$1: build"; tail -20 "$O/b.$1" | cut -c1-200; }; (cd public/assets && find . -type f | sort | xargs -d '\n' md5sum) > "$O/built.$1"; echo "$(wc -l < "$O/built.$1") built files"; APP_ENV=prod SERVER_ENVIRONMENT=prod APP_DEBUG=0 php bin/console cache:clear > /dev/null 2>&1
 APP_ENV=prod SERVER_ENVIRONMENT=prod APP_DEBUG=0 PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:$2 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; mkdir -p "$O/pic.$1"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/admin.js" http://127.0.0.1:$2 "$O/who" "$O/pic.$1" && ok "$1: the administration loads" || { no "$1: load"; grep -hE "CRITICAL|ERROR" var/log/prod.log | tail -3 | cut -c1-400; }; kill $s; }
composer show se7enxweb/admin-ui-assets | grep ^versions; (cd $A && find . -type f | sort | xargs -d '\n' md5sum) > "$O/v.old"; round old 8101
cat composer.lock > "$O/old.lock"; composer update se7enxweb/admin-ui-assets --no-progress --no-ansi > "$O/u" 2>&1 && ok "composer update" || { no "composer update"; tail -20 "$O/u"; }; grep -E '^  - Upgr|advisor' "$O/u" | sort -u; composer show se7enxweb/admin-ui-assets | grep ^versions; git status --porcelain | head -20
(cd $A && find . -type f | sort | xargs -d '\n' md5sum) > "$O/v.new"; echo "$(wc -l < "$O/v.old") files in the package; different:"; diff "$O/v.old" "$O/v.new" | grep '^>' | awk '{print "   " $3}'
round new 8102; cmp "$O/built.old" "$O/built.new" && ok "the built files are the same, byte for byte" || { no "built files differ"; diff "$O/built.old" "$O/built.new" | head; }
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
