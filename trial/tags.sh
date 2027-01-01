#!/usr/bin/env bash
# tags.sh <version of Legacy> <version name for the bundle>: the editor toolbar before, after, and with a short list of tags
set -u; V=$1 N=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; S=se7enxweb/exponential-platform-custom-tags-bundle; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
has(){ python3 -c "import json,sys;sys.exit(0 if '$2' in json.load(open('$1')).get('scripts',{}) else 1)"; }
composer create-project se7enxweb/exponential-platform-legacy:$V p --no-progress --no-ansi > "$O/c" 2>&1 && ok "create-project $V" || { no create-project; tail -20 "$O/c"; exit 1; }; cd p
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
[ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1; }
php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 && ok database || { no database; tail -8 "$O/x"; }
php bin/console assets:install --symlink --relative public > /dev/null 2>&1; yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 && ok "yarn install" || { no "yarn install"; tail -5 "$O/x"; }
if has composer.json ibexa-assets; then composer ibexa-assets > "$O/x" 2>&1 && ok "ibexa-assets" || { no ibexa-assets; tail -8 "$O/x"; }; else yarn ibexa:build > "$O/x" 2>&1 && ok "ibexa:build" || { no ibexa:build; tail -8 "$O/x"; }; fi
yarn build > "$O/x" 2>&1 && ok "site theme" || { no "site theme"; tail -8 "$O/x"; }
c(){ php bin/console cache:clear > "$O/cc" 2>&1 || { no "cache:clear"; tail -5 "$O/cc"; }; php bin/console assets:install --symlink --relative public > /dev/null 2>&1; }
look(){ echo "== $1: $(composer show $S 2>/dev/null | sed -n 's/^versions *: //p')"; PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:$2 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/toolbar.js" http://127.0.0.1:$2 "$O/pic.$1" && ok "$1: no script errors" || { no "$1: editor"; curl -s -o "$O/pg" -w "sign-in page HTTP %{http_code}, %{size_download} bytes\n" http://127.0.0.1:$2/admin/login; tail -4 "$O/srv" | cut -c1-240; grep -h CRITICAL var/log/prod.log | tail -2 | cut -c1-500; }; kill $s; n(){ python3 -c "import json;print(json.load(open('$O/pic.$1/count.json'))['$2'])"; }; t=$(n $1 tags) e=$(n $1 empty); }
c; look before 8301; [ "${e:-0}" -gt 0 ] && ok "before: the fault is there, $e of $t buttons of the library without a picture" || no "before: no fault seen"; b=$t
composer config repositories.ct "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/ct\",\"options\":{\"symlink\":false,\"versions\":{\"$S\":\"$N\"}}}"
composer update $S --no-progress --no-ansi > "$O/u" 2>&1 && ok "composer update" || { no "composer update"; tail -15 "$O/u"; }; cmp "$GITHUB_WORKSPACE/ct/src/Config/RichTextConfigBuilder.php" vendor/$S/src/Config/RichTextConfigBuilder.php && ok "the changed files are installed"
c; look after 8302; [ "$e" = 0 ] && [ "$t" = "$b" ] && ok "after: $t buttons of the library, every one with a picture" || no "after: $e of $t without a picture, before $b buttons"
printf 'exponential_platform_custom_tags:\n    tag_set: none\n    enabled: [callout, accordion, code_block, video_player]\n' > config/packages/exponential_platform_custom_tags.yaml
c; look short 8303; [ "$t" = 4 ] && [ "$e" = 0 ] && ok "short list: 4 buttons" || no "short list: $t buttons, $e without a picture"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
