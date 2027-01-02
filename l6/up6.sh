#!/usr/bin/env bash
# up6.sh legacy|nexus sqlite|mariadb early|final: an existing project of the last version, updated with the commands of the note in their order
set -u; export COMPOSER_NO_AUDIT=0; T=$1 B=$2 M=$3; H=$(cd "$(dirname "$0")"; pwd); W=$GITHUB_WORKSPACE; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0
[ $T = legacy ] && { V=v6.0.0.4; I=exponential-oss; A=/admin; } || { V=v6.0.0.5; I=exponential-media; A=/adminui; }
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ c=0; yes yes 2>/dev/null | env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 /usr/bin/time -f '   peak %M KB' "$@" > "$O/x" 2>&1 || c=$?; echo "== $(echo "$*" | cut -c1-150): exit $c, $(grep '   peak' "$O/x")"; }
must(){ run "$@"; [ $c = 0 ] || { no "$(echo "$*" | cut -c1-90)"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -40 | cut -c1-300; }; }
sudo apt-get install -y time > /dev/null 2>&1; php -v | head -1; cd "$HOME/plain"; must composer create-project se7enxweb/exponential-platform-$T:$V p --no-interaction; cd p || exit 1
if [ $B = mariadb ]; then R=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+'); U='mysql://root:root@127.0.0.1:3306/exponential'; X="$U?serverVersion=mariadb-$R&charset=utf8mb4"; else U=sqlite; X='sqlite:///%kernel.project_dir%/var/data.db'; fi
echo "DATABASE_URL=\"$X\"" >> .env.local; grep -hE '^APP_ENV' .env .env.local; run php bin/console exponential:install $I --no-interaction
run php bin/console ezpublish:legacybundles:install_extensions --relative; run php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php
run yarn install; run composer ibexa-assets; for s in build:dev dev; do grep -q "\"$s\":" package.json && { run yarn $s; break; }; done
idx(){ php "$H/index.php" "$U" | cut -c1-90; }
pages(){ php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & S=$!; sleep 3; for p in / $A/login /legacy_site/ /legacy_admin/user/login; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); [ "$s" = 200 ] && ok "$1: $p 200" || { no "$1: $p $s"; grep -oE '<title>[^<]*' "$O/page" | head -1; }; done; kill $S; }
pages before; idx; cp config/bundles.php "$O/bundles.php"; cp composer.json "$O/composer.json"
if [ $M = early ]; then composer config repositories.core "{\"type\":\"path\",\"url\":\"$W/core\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/exponential-platform-dxp-core\":\"6.0.0.12\"}}}"; fi
echo "#### the steps of the note"
grep -n '"netgen/layouts-core"' symfony.lock && { echo "   the entry netgen/layouts-core is taken out"; python3 -I -c "import json;d=json.load(open('symfony.lock'));d.pop('netgen/layouts-core');open('symfony.lock','w').write(json.dumps(d,indent=4)+chr(10))"; }
L="se7enxweb/exponential-platform-dxp-core se7enxweb/legacy-bridge se7enxweb/site-bundle se7enxweb/tagsbundle se7enxweb/sevenx_exponential_platform_v5_database_translator se7enxweb/exponential se7enxweb/fieldtype-richtext se7enxweb/exponential-platform-custom-tags-bundle se7enxweb/ezplatform-xmltext-fieldtype se7enxweb/bcwebsitestatistics lcobucci/jwt se7enxweb/layouts-core se7enxweb/layouts-ibexa se7enxweb/exponential-velocity --with-dependencies"
[ $T = nexus ] && L="${L/se7enxweb\/site-bundle/se7enxweb/site-bundle se7enxweb/information-collection-bundle}"
must composer update $L; grep -E '^  - (Upgr|Down|Inst|Remov)|advisor' "$O/x" | grep -v Extracting | sort -u | cut -c1-150
must php bin/console cache:clear; must php bin/console ibexa:doctrine:migrations:migrate; [ -d node_modules ] || must yarn install; must composer ibexa-assets; must php bin/console cache:clear
diff "$O/bundles.php" config/bundles.php && ok "config/bundles.php is the same"; pages after; idx
for a in "" "--processes=1"; do run php bin/console exponential:reindex $a; echo "   reindex ends with $c"; idx; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
