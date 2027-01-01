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
 [ -z "${FROM_EXPONENTIAL-}" ] || { php bin/console ezxmltext:convert-to-richtext --no-progress --concurrency 1 --user admin -n > "$O/conv" 2>&1; echo "  conversion exit $?: $(grep -vE 'Deprecated|^ *$' "$O/conv" | grep -iE 'converted|unchanged|error|warning' | head -6 | cut -c1-260 | tr '\n' '|')"; c; SHOW=1 php "$H/store.php" read "$O/ids.$2" 2>&1 | grep '^  ' | cut -c1-600; }
 PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:$2 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/edit.js" http://127.0.0.1:$2 "$O/ids.$2" "$O/pic.$2" ${3-} || no "$1: the browser script stopped"; kill $s
 php "$H/store.php" read "$O/ids.$2" > "$O/a.$2" 2>&1; grep '^  ' "$O/a.$2" || { no "$1: reading"; head -5 "$O/a.$2" | cut -c1-400; }; k=$(grep -c '^  KEPT' "$O/a.$2"); n=$(grep -cE '^  (KEPT|CHANGED|NOT)' "$O/a.$2"); [ "$k" = "$n" ] && ok "$1: all $n texts kept" || no "$1: only $k of $n texts kept"; }
[ "$(composer show $S | sed -n 's/^versions *: \* *//p')" = "v$N" ] || { composer require "$S:$N" -W --no-progress --no-ansi > "$O/u" 2>&1 && ok "update to $N" || { no "bundle $N"; tail -15 "$O/u"; }; }
printf 'ibexa_fieldtype_richtext:\n    custom_tags:\n        own_note:\n            template: "@ibexadesign/field_type/own_note.html.twig"\n            icon: "/bundles/own.svg#a"\n            attributes:\n                level: {type: string}\n                note_by: {type: string}\n' > config/packages/own_tag.yaml
L=$(ls -d ezpublish_legacy vendor/se7enxweb/exponential 2>/dev/null | head -1); (cd "$L" && php "$H/legacy.php" "$O/legacy.json" > "$O/leg" 2>&1); grep -c 'Exponential stores,' "$O/leg"
case "$V" in v4*) ;; v5*) composer require se7enxweb/ezplatform-xmltext-fieldtype:5.x-dev --no-progress --no-ansi > "$O/u" 2>&1 || no converter;; *) composer require se7enxweb/ezplatform-xmltext-fieldtype:6.x-dev --no-progress --no-ansi > "$O/u" 2>&1 || no converter;; esac
both(){ unset FROM_EXPONENTIAL; try "$1" $2; [ -s "$O/legacy.json" ] && { export FROM_EXPONENTIAL="$O/legacy.json"; try "$1, texts written by Exponential" $3; }; unset FROM_EXPONENTIAL; }
W=vendor/se7enxweb/fieldtype-richtext/src/bundle/Resources/public/js/CKEditor/custom-tags; B=main; case $V in v4*) B=4.6;; v6*) B=6.x;; esac
for f in block-custom-tag/custom-tag-editing.js block-custom-tag/custom-tag-settings-command.js inline-custom-tag/inline-custom-tag-editing.js; do cmp -s "$W/$f" "$H/orig/$B/$(basename $f)" || { no "the installed $f is not the file the change was made for"; exit 1; }; done; ok "the change was made for the released files ($B)"
k=$bad; both "released" 8701 8702; bad=$k; echo "(the released state does not decide the result)"
for f in block-custom-tag/custom-tag-editing.js block-custom-tag/custom-tag-settings-command.js inline-custom-tag/inline-custom-tag-editing.js; do cat "$H/cure/$B/$(basename $f)" > "$W/$f"; done
if has composer.json ibexa-assets; then composer ibexa-assets > "$O/x" 2>&1; else yarn ibexa:build > "$O/x" 2>&1; fi && ok "the administration builds with the change" || { no build; tail -8 "$O/x"; }
both "changed editor" 8703 8704
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
