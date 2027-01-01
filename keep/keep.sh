#!/usr/bin/env bash
# keep.sh <version of Legacy> <bundle version>: do texts keep a tag the editor does not offer?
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
try(){ echo "== $1, bundle $(composer show $S | sed -n 's/^versions *: //p'), fieldtype-richtext $(composer show se7enxweb/fieldtype-richtext | sed -n 's/^versions *: //p')"; c; php "$H/store.php" create "$O/ids.$2" 2>&1 | grep '^  ' | cut -c1-400; [ -s "$O/ids.$2" ] || { no "$1: nothing stored"; php "$H/store.php" create "$O/ids.$2" 2>&1 | head -5 | cut -c1-400; return; }
 [ -z "${FROM_EXPONENTIAL-}" ] || { php bin/console ezxmltext:convert-to-richtext --no-progress --concurrency 1 --user admin -n > "$O/conv" 2>&1; echo "  conversion exit $?: $(grep -iE 'converted|unchanged|error' "$O/conv" | head -4 | cut -c1-160 | tr '\n' ' ')"; c; }
 PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:$2 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/edit.js" http://127.0.0.1:$2 "$O/ids.$2" "$O/pic.$2" ${3-} || no "$1: the browser script stopped"; kill $s
 php "$H/store.php" read "$O/ids.$2" > "$O/a.$2" 2>&1; grep '^  ' "$O/a.$2" || { no "$1: reading"; head -5 "$O/a.$2" | cut -c1-400; }; k=$(grep -c '^  KEPT' "$O/a.$2"); n=$(grep -cE '^  (KEPT|CHANGED|NOT)' "$O/a.$2"); [ "$k" = "$n" ] && ok "$1: all $n texts kept" || no "$1: only $k of $n texts kept"; }
[ "$(composer show $S | sed -n 's/^versions *: \* *//p')" = "v$N" ] || { composer require "$S:$N" -W --no-progress --no-ansi > "$O/u" 2>&1 && ok "update to $N" || { no "bundle $N"; tail -15 "$O/u"; }; }
case "$V" in v5*) composer require se7enxweb/ezplatform-xmltext-fieldtype:5.x-dev --no-progress --no-ansi > "$O/u" 2>&1 && export FROM_EXPONENTIAL=1 || { no "converter"; tail -8 "$O/u" | cut -c1-200; };; esac
build(){ if has composer.json ibexa-assets; then composer ibexa-assets > "$O/x" 2>&1; else yarn ibexa:build > "$O/x" 2>&1; fi && ok "$1: the administration builds" || { no "$1: build"; tail -8 "$O/x"; }; }
P=vendor/$S/src/Config/RichTextConfigBuilder.php; W=vendor/se7enxweb/fieldtype-richtext/src/bundle/Resources/public/js/CKEditor/custom-tags/block-custom-tag; B=5.0.x; case $V in v4*) B=4.6;; v6*) B=6.x;; esac; cat "$P" > "$O/orig.php"
printf 'ibexa_fieldtype_richtext:\n    custom_tags:\n        own_note:\n            template: "@ibexadesign/field_type/own_note.html.twig"\n            icon: "/bundles/own.svg#a"\n            attributes:\n                level: {type: string}\n                note_by: {type: string}\n' > config/packages/own_tag.yaml
k=$bad; try "released" 8501 accordion; bad=$k; echo "(the released state is expected to lose values; it does not decide the result)"
cat "$H/cure/pkg/RichTextConfigBuilder.php" > "$P"; try "package gives the settings of all tags" 8502; cat "$O/orig.php" > "$P"
for f in custom-tag-editing.js custom-tag-settings-command.js; do cmp -s "$W/$f" "$H/cure/orig-$B/$f" || echo "note: the installed $f differs from the branch"; cat "$H/cure/$B/$f" > "$W/$f"; done; build "changed editor"; try "editor keeps what it does not know" 8503
printf 'exponential_platform_custom_tags:\n    tag_set: none\n    enabled: [accordion, code_block, video_player]\n' > config/packages/exponential_platform_custom_tags.yaml; try "changed editor, short list" 8504
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
