#!/usr/bin/env bash
# editor.sh <version of Legacy> <version name of the bundle> <constraint>: new project, composer require, one block and one inline tag
set -u; V=$1 N=$2 C=$3 A=$4 NEW=$5; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/pic"; bad=0; S=se7enxweb/exponential-platform-custom-tags-bundle
for v in $(env | grep -oE '^(COMPOSER|APP|SYMFONY)_[A-Z_]*'); do echo "not used here: $v"; unset $v; done
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ t=$1; shift; "$@" > "$O/x" 2>&1 && ok "$t" || { no "$t"; grep -vE '^ *$|^  - ' "$O/x" | tail -25 | cut -c1-400; return 1; }; }
command -v yarn > /dev/null || npm install -g yarn > /dev/null 2>&1; echo "node $(node -v), yarn $(yarn -v), $(php -v | head -1)"
case $V in v2.5*) old=1 W=web;; *) old= W=public;; esac
if [ $old ]; then export SYMFONY_ENV=dev; composer create-project se7enxweb/exponential-platform-legacy:$V p -n --no-progress --no-ansi > "$O/x" 2>&1; c=$?
else composer create-project se7enxweb/exponential-platform-legacy:$V p -n --no-progress --no-ansi > "$O/x" 2>&1; c=$?; fi
[ $c = 0 ] && ok "create-project $V" || { no "create-project $V, exit $c"; grep -vE '^ *$|^  - ' "$O/x" | tail -30 | cut -c1-400; }; grep -iE 'advisor' "$O/x" | head -3; [ -f p/vendor/autoload.php ] || exit 1; cd p
if [ $old ]; then 
 docker run -d --name database -p 3306:3306 -e MYSQL_ROOT_PASSWORD=root -e MYSQL_DATABASE=ezplatform mariadb:10.11 --character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_520_ci > /dev/null; for i in $(seq 60); do docker exec database mariadb -h127.0.0.1 -uroot -proot -e 'SELECT 1' > /dev/null 2>&1 && break; sleep 2; done
 sed -i 's/env(DATABASE_HOST): .*/env(DATABASE_HOST): 127.0.0.1/;s/env(DATABASE_PASSWORD): .*/env(DATABASE_PASSWORD): root/' app/config/parameters.yml
else echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local; fi
[ -f bin/install-legacy-links ] && php bin/install-legacy-links > /dev/null 2>&1
if php bin/console list --raw 2>/dev/null | grep -q '^exponential:install'; then run "database" php bin/console exponential:install exponential-oss -n; else php bin/console list --raw 2>/dev/null | grep -E 'install|database' | cut -c1-120; run "database" php bin/console ezplatform:install clean -n; fi
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 && ok "yarn install" || { no "yarn install"; tail -5 "$O/x"; }
[ "$NEW" = yes ] && { cp -r "$H/../new/3.x/." "$GITHUB_WORKSPACE/ct/"; echo "   with the correction of the add menu"; }
echo "== composer require, as the notes say"; composer config repositories.ct "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/ct\",\"options\":{\"symlink\":false,\"versions\":{\"$S\":\"$N\"}}}"
sed -i -E "s/(\"se7enxweb\/fieldtype-richtext\": )\"[^\"]*\"/\1\"^$NEW\"/" "$GITHUB_WORKSPACE/ct/composer.json"; grep richtext "$GITHUB_WORKSPACE/ct/composer.json"
composer require -n "$S:$C" --no-progress --no-ansi --dry-run > "$O/x" 2>&1; echo "for a project with the older editor in its lock file, composer require alone: exit $?"; grep -E 'locked|lower|^  - (Up|Down)' "$O/x" | cut -c1-200 | head -5
composer update -n $S se7enxweb/fieldtype-richtext --no-progress --no-ansi > "$O/x" 2>&1; c=$?; [ $c = 0 ] && ok "composer update with both names" || { no "composer update, exit $c"; grep -vE '^ *$|^  - ' "$O/x" | tail -25 | cut -c1-400; }; grep -E '^  - (Up|Down)gr' "$O/x" | sort -u
echo "site-bundle of the new project: $(composer show se7enxweb/site-bundle 2>/dev/null | grep ^versions)"; composer update -n se7enxweb/site-bundle --no-progress --no-ansi > "$O/y" 2>&1 && ok "composer update se7enxweb/site-bundle" || { no "composer update se7enxweb/site-bundle"; tail -20 "$O/y" | cut -c1-300; }; echo "site-bundle now: $(composer show se7enxweb/site-bundle 2>/dev/null | grep ^versions)"
grep -iE 'advisor|Configuring|custom-tags' "$O/x" | sort -u | head -8; composer show 2>/dev/null | grep -E 'custom-tags|richtext|admin-ui ' | cut -c1-110
cmp "$GITHUB_WORKSPACE/ct/src/Config/RichTextConfigBuilder.php" vendor/$S/src/Config/RichTextConfigBuilder.php && ok "the files of this commit are installed" || no "other files installed"
if [ $old ]; then grep -q CustomTags app/AppKernel.php || { sed -i '0,/new EzSystems\\EzPlatformRichTextBundle\\EzPlatformRichTextBundle(),/s//&\n            new Exponential\\Platform\\CustomTags\\ExponentialPlatformCustomTagsBundle(),/' app/AppKernel.php; grep -n CustomTags app/AppKernel.php; }; else grep -n CustomTags config/bundles.php || no "not registered"; fi
run assets:install php bin/console assets:install --symlink --relative $W; run cache:clear php bin/console cache:clear
if [ $old ]; then php bin/console assetic:dump > /dev/null 2>&1; run "assets of the administration" yarn encore dev || yarn run 2>&1 | head -20
elif grep -q '"ez": "encore' package.json; then run 'yarn ez' yarn ez; elif grep -q '"ibexa-assets"' composer.json; then run ibexa-assets composer ibexa-assets; elif grep -q 'ibexa:build' package.json || yarn run 2>/dev/null | grep -q ibexa:build; then run ibexa:build yarn ibexa:build; else run "yarn ez" yarn ez; fi
grep -q '"build"' package.json && { yarn build > "$O/x" 2>&1 || echo "   the theme of the site does not build here"; }
E1="app.php"; [ $old ] || E1=index.php
SLOW_LOG="$O/slow" PHP_CLI_SERVER_WORKERS=4 ENTRY=$E1 php -S 127.0.0.1:8300 -t "$PWD/$W" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3
php bin/console debug:config ${old:+ezrichtext} > /dev/null 2>&1
look(){ : > "$O/slow"; NODE_PATH=$RUNNER_TEMP/pw/node_modules "$NODE24" "$H/editor.js" "$@" "$A"; c=$?; [ $c = 0 ] && ok "editor, $1" || { no "editor, $1"; echo "   what the server did for longer than 30 s:"; head -60 "$O/slow" | cut -c1-200; tail -3 "$O/srv" | cut -c1-240; grep -hE 'CRITICAL' var/log*/*.log 2>/dev/null | tail -3 | cut -c1-600; }; return $c; }
B=http://127.0.0.1:8300
if look create $B "$O/pic" "$O/state"; then id=$(php "$H/stored.php" $(cat "$O/state") id | tail -1)
 php "$H/stored.php" $id show | tee "$O/first"; for t in callout abbreviation; do grep -q "name=\"$t\"" "$O/first" && ok "$t is stored" || no "$t is not stored"; done
 v=$(php "$H/stored.php" $id draft | tail -1); look again $B "$O/pic" "$id/$v" && { php "$H/stored.php" $id show > "$O/second"; cmp "$O/first" "$O/second" && ok "opened again and published: the same text, byte for byte" || { no "the text changed"; diff "$O/first" "$O/second" | cut -c1-900; }; }
 [ "$NEW" = yes ] && { echo "== the menus"; . "$H/menus.sh"; }
 echo "== the tag callout is no longer offered"; D=config/packages; [ $old ] && { D=app/config; printf '\nexponential_platform_custom_tags:\n    disabled: [callout, abbreviation]\n' >> app/config/config.yml; } || { mkdir -p $D; printf 'exponential_platform_custom_tags:\n    disabled: [callout, abbreviation]\n' > $D/exponential_platform_custom_tags.yaml; }
 run cache:clear php bin/console cache:clear; v=$(php "$H/stored.php" $id draft | tail -1); look unknown $B "$O/pic" "$id/$v" && { php "$H/stored.php" $id show > "$O/third"; cmp "$O/first" "$O/third" && ok "a tag that is not offered is kept" || { no "a tag that is not offered: the text changed"; diff "$O/first" "$O/third" | cut -c1-900; }; }
fi; kill $s
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
