#!/usr/bin/env bash
# l6.sh legacy|nexus sqlite|mariadb early|final: the lock of the next version, and a new project made with it
# mid: core is published, the other two come from their branches
# early: core, media-site-data and site-installer-bundle come from their branches under the coming version numbers
set -u; export COMPOSER_NO_AUDIT=0; T=$1 B=$2 M=$3; H=$(cd "$(dirname "$0")"; pwd); W=$GITHUB_WORKSPACE; O=$RUNNER_TEMP/o; mkdir -p "$O" "$W/out" "$HOME/plain"; bad=0
[ $T = legacy ] && { V=6.0.0.5; I=exponential-oss; A=/admin; } || { V=6.0.0.6; I=exponential-media; A=/adminui; }; N=exponential-platform-$T
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ c=0; /usr/bin/time -f '   peak %M KB' "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "== $(echo "$*" | cut -c1-150): exit $c, $(grep '   peak' "$O/x")"; }
must(){ run "$@"; [ $c = 0 ] || { no "$(echo "$*" | cut -c1-90)"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -40 | cut -c1-300; }; }
sudo apt-get install -y time > /dev/null 2>&1; php -v | head -1; php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'
cd "$W/src" && git apply "$H/$T-$V.diff" && ok "the changes apply to $(git rev-parse HEAD)" || { no "the changes do not apply"; exit 1; }; python3 -I "$H/settings.py"
early(){ [ $M = final ] && return 0; [ $M = early ] && composer config repositories.core "{\"type\":\"path\",\"url\":\"$W/core\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/exponential-platform-dxp-core\":\"6.0.0.12\"}}}"
  [ $T = nexus ] || return 0; composer config repositories.msd "{\"type\":\"path\",\"url\":\"$W/msd\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/media-site-data\":\"4.0.0.2\"}}}"; composer config repositories.sib "{\"type\":\"path\",\"url\":\"$W/sib\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/site-installer-bundle\":\"5.0.0.1\"}}}"; }
cp composer.json "$O/composer.json"; cp composer.lock "$O/before.lock"; early
P="se7enxweb/exponential-platform-dxp-core se7enxweb/fieldtype-richtext se7enxweb/legacy-bridge se7enxweb/site-bundle se7enxweb/tagsbundle se7enxweb/sevenx_exponential_platform_v5_database_translator se7enxweb/layouts-core se7enxweb/layouts-ibexa se7enxweb/exponential se7enxweb/exponential-velocity se7enxweb/bcwebsitestatistics se7enxweb/eztags se7enxweb/sevenx-themes-react lcobucci/jwt se7enxweb/exponential-platform-custom-tags-bundle se7enxweb/ezplatform-xmltext-fieldtype"
[ $T = nexus ] && P="$P se7enxweb/media-site-data netgen/media-site-data se7enxweb/site-installer-bundle se7enxweb/ibexa-site-api se7enxweb/information-collection-bundle"
must composer update $P --minimal-changes --with-dependencies --no-install --no-scripts --no-progress --no-ansi; grep -E '^  - ' "$O/x" | sort -u | cut -c1-170
must composer validate --no-check-publish --no-ansi; must composer audit --locked --abandoned=ignore --no-ansi; grep -iE 'advisor' "$O/x"
python3 -I - "$O/before.lock" composer.lock <<'P'
import json,sys
a,b=({p['name']:p['version'].lstrip('v') for k in('packages','packages-dev') for p in json.load(open(f))[k]} for f in sys.argv[1:])
print('#### the table of the note')
for n in sorted(a|b):
    if a.get(n)!=b.get(n): print(f"| `{n}` | {a.get(n,'not installed')} | {b.get(n,'removed')} |")
P
git diff -- composer.lock > "$W/out/$T-$V.$M.lock.diff"
[ -z "${STOP:-}" ] || { [ $bad = 0 ]; exit; }
echo "#### a new project in dev, with the scripts of Composer"; rm -rf .git; cd "$HOME/plain"
must composer create-project "se7enxweb/$N:6.0.0.999" p --no-interaction --no-ansi --repository "{\"type\":\"path\",\"url\":\"$W/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"6.0.0.999\"}}}"; cd p || exit 1
if [ $B = mariadb ]; then R=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+'); docker exec db mariadb -h127.0.0.1 -uroot -proot -e "SELECT VERSION(), @@GLOBAL.innodb_snapshot_isolation" | tail -1; U='mysql://root:root@127.0.0.1:3306/exponential'; X="$U?serverVersion=mariadb-$R&charset=utf8mb4"; else U=sqlite; X='sqlite:///%kernel.project_dir%/var/data.db'; fi
{ echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$X\""; } >> .env.local; grep -hE '^APP_ENV' .env
must php bin/console exponential:install $I --no-interaction; cp "$O/x" "$O/install"; grep -iE 'not indexed|could not be indexed' "$O/x" | cut -c1-250
php bin/console ezpublish:legacybundles:install_extensions --relative > /dev/null 2>&1; php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php > /dev/null 2>&1
must yarn install --non-interactive; grep -q '"ibexa-assets"' composer.json && must composer ibexa-assets --no-ansi; for s in build:dev dev; do grep -q "\"$s\":" package.json && { must yarn $s; break; }; done
must php bin/console ibexa:doctrine:migrations:migrate -n --allow-no-migration; must php bin/console cache:clear
echo "#### the search index"; idx(){ php "$H/index.php" "$U" | cut -c1-200; }; idx
for a in "" "" "--processes=1"; do run php bin/console exponential:reindex $a; idx; done
echo "#### pages"; php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & S=$!; sleep 3
for p in / $A/login /legacy_site/ /legacy_admin/user/login; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); [ "$s" = 200 ] && ok "$p 200, $(stat -c %s "$O/page") bytes" || { no "$p $s"; grep -oE '<title>[^<]*' "$O/page" | head -1; }; done
for p in / /legacy_site/; do echo "   Google on $p: $(curl -sL "http://127.0.0.1:8080$p" | grep -ciE 'googletagmanager|google-analytics|gtag')"; done
curl -sL http://127.0.0.1:8080/legacy_site/ | grep -iE 'googletagmanager|google-analytics|gtag' | sed -E 's/(G|GTM|UA)-[A-Z0-9-]{5,}/<id>/g' | cut -c1-300; grep -rn '^Urchin=' ezpublish_legacy/settings ezpublish_legacy/extension/*/settings 2>/dev/null | sed -E 's/Urchin=.+/Urchin=<a value>/' | head -12
grep -rnE 'googletagmanager|google-analytics|gtag' ezpublish_legacy/design ezpublish_legacy/extension/*/design ezpublish_legacy/extension/*/autoloads ezpublish_legacy/extension/*/settings ezpublish_legacy/settings 2>/dev/null | sed -E 's/(G|GTM|UA)-[A-Z0-9-]{5,}/<id>/g' | cut -c1-210 | head -30
NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/outside.js" http://127.0.0.1:8080 / $A/login /legacy_site/ /legacy_admin/user/login; kill $S
echo "#### both systems, one database"; mkdir -p tests/sqlite; cp "$H"/sqlite/*.php tests/sqlite/
for s in legacy_editing legacy_classes; do run php bin/console --siteaccess=legacy_admin ezpublish:legacy:script ../tests/sqlite/$s.php --run=main; grep -E '^(PASS|FAIL)|FAIL' "$O/x" | head -12 | cut -c1-200; grep -q '^PASS' "$O/x" && ok $s || { no $s; tail -15 "$O/x" | cut -c1-300; }; done
php bin/console cache:pool:clear --all > /dev/null 2>&1; run php tests/sqlite/edit_content.php existing main; [ $c = 0 ] && ok "the platform edits it" || { no "the platform edits it"; tail -15 "$O/x" | cut -c1-300; }
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
