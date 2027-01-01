#!/usr/bin/env bash
# req.sh <package> <version> <old|current>: composer update without and with "se7enxweb/admin-ui-assets" in the requirements of se7enxweb/admin-ui
set -u; P=$1 V=$2 K=$3; export WANT=$4 AS=$5; O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
php -r '$f="adminui/composer.json"; $d=json_decode(file_get_contents($f),true); $d["require"]["se7enxweb/admin-ui-assets"]=getenv("WANT"); ksort($d["require"]); file_put_contents($f,json_encode($d,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE)."\n");'
composer validate --no-check-publish --no-check-lock --no-ansi adminui/composer.json | head -5
c=0; if [ $K = branch ]; then git clone -q --depth 1 -b $V https://github.com/$P p || c=$?; else composer create-project $P:$V p --no-scripts --no-progress --no-ansi > "$O/c" 2>&1 || c=$?; fi; echo "create-project $P $V exit $c"; [ $c = 0 ] || tail -25 "$O/c" | cut -c1-250; cd p || exit 1
if [ $K = old ]; then composer config --unset conflict.ibexa/core 2>/dev/null; php -r '$d=json_decode(file_get_contents("composer.json"),true); unset($d["conflict"]["ibexa/core"]); $d["require"]["se7enxweb/site-legacy-bundle"]="v2.0.0-p3"; file_put_contents("composer.json",json_encode($d,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE)."\n");'; fi
grep -nE '"se7enxweb/(oss|exponential-platform-dxp)"' composer.json
ops(){ c=0; composer update --dry-run --no-scripts --no-progress --no-ansi > "$O/$1" 2>&1 || c=$?; echo "$1: composer update exit $c; $(grep -E 'Lock file operations|Nothing to modify' "$O/$1" | head -1)"; [ $c = 0 ] || { no "$1"; grep -vE '^ *$' "$O/$1" | tail -25 | cut -c1-300; }; grep -E '^  - ' "$O/$1" | sort -u > "$O/$1.ops"; grep 'admin-ui' "$O/$1.ops" | sed 's/^/   /'; }
ops without; composer config repositories.adminui '{"type":"path","url":"../adminui","options":{"symlink":false,"versions":{"se7enxweb/admin-ui":"'$AS'"}}}'; ops with
echo "--- difference of the operations:"; diff "$O/without.ops" "$O/with.ops" | grep '^[<>]'
c=0; composer update --no-scripts --no-progress --no-ansi > "$O/u" 2>&1 || c=$?; [ $c = 0 ] && ok "composer update with the requirement" || { no "composer update"; tail -20 "$O/u" | cut -c1-250; }
composer show --no-ansi 2>/dev/null | grep -E 'admin-ui' | cut -c1-90; echo "folders: $(ls -d vendor/*/admin-ui-assets vendor/*/admin-ui | tr '\n' ' ')"
[ "$(ls -d vendor/*/*admin-ui-assets | wc -l)" = 1 ] && [ -f vendor/se7enxweb/admin-ui-assets/src/bundle/Resources/public/vendors/leaflet/dist/leaflet.js ] && ok "one copy of the assets, where the administration reads them" || no "copies of the assets"
m=0; for f in $(grep -ohE "vendor/se7enxweb/admin-ui-assets/[^'\"]+" vendor/se7enxweb/admin-ui/src/bundle/Resources/encore/*.js | sort -u); do [ -e $f ] || { echo "   missing: $f"; m=1; }; done; [ $m = 0 ] && ok "every file named in the asset configuration exists" || no "files missing"
composer audit --abandoned=ignore --no-ansi && ok audit || no audit
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
