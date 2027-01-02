#!/usr/bin/env bash
# t.sh <branch>: content types of a shared database, with the kernel file as released and corrected
set -u; B=$1 MODE=$2; H=$(cd "$(dirname "$0")"; pwd); bad=0; export SQLITE_FILE=$PWD/project/var/data_dev.db
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
composer config -g github-oauth.github.com "$GH"; repo="{\"type\":\"path\",\"url\":\"$PWD/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/exponential-platform-legacy\":\"$B-dev\"}}}"
composer create-project se7enxweb/exponential-platform-legacy project "$B-dev" --repository="$repo" --no-progress > c.log 2>&1 || { tail -30 c.log; exit 1; }
cd project; [ $MODE = before ] || composer update se7enxweb/exponential --no-progress > ../u.log 2>&1 || { tail -30 ../u.log; exit 1; }
cp -r "$H" tests/core
printf 'APP_ENV=dev\nSERVER_ENVIRONMENT=dev\nAPP_SECRET=%s\nDATABASE_URL="%s"\nMESSENGER_TRANSPORT_DSN=sync://\nSEARCH_ENGINE=legacy\n' "$(openssl rand -hex 16)" "$DATABASE_URL" > .env.local
for p in exponential exponential-platform-dxp-core legacy-bridge sevenx_exponential_platform_v5_database_translator; do composer show se7enxweb/$p | grep -E '^(versions|source)' | sed "s#^#$p #"; done
{ php bin/console exponential:install --no-interaction exponential-oss && php bin/console ezpublish:legacybundles:install_extensions --relative && php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php; } > ../i.log 2>&1 || { tail -30 ../i.log; exit 1; }
K=ezpublish_legacy/kernel/classes/ezpersistentobject.php
use(){ cp "$H/$1.php" "$(readlink -f $K)"; echo "== kernel file: $1"; }
leg(){ s=$1; shift; echo "-- $s $*"; php bin/console --siteaccess=legacy_admin ezpublish:legacy:script ../tests/core/$s.php "$@" > ../o.txt 2>&1; grep -E '^(ok|FAILED|PASS|FAIL)|rror|ception' ../o.txt | cut -c1-500 | head -20; php bin/console cache:pool:clear --all > /dev/null 2>&1; grep -q '^PASS' ../o.txt; }
plat(){ echo "-- platform, existing $1"; php tests/core/edit_content.php existing "$1" 2>&1 | grep -E '^(ok|FAILED|PASS|FAIL|  )' | cut -c1-400 | tee ../p.txt; grep -q '^PASS' ../p.txt; }
q(){ echo "-- $1"; php "$H/sql.php" "$(cat "$H/$1.sql")"; }
state(){ php "$H/sql.php" "SELECT id, identifier, status FROM ibexa_content_type WHERE identifier LIKE 'legacy%' ORDER BY id, status; SELECT id, content_type_id, status, identifier, is_thumbnail FROM ibexa_content_type_field_definition WHERE content_type_id IN (SELECT id FROM ibexa_content_type WHERE identifier LIKE 'legacy%') ORDER BY id, status; SELECT content_type_id, content_type_status, name FROM ibexa_content_type_name WHERE content_type_id IN (SELECT id FROM ibexa_content_type WHERE identifier LIKE 'legacy%') ORDER BY 1, 2"; }
if [ $MODE = before ]; then
  echo "#### the kernel before #829, as the lock has it"; grep -c UndefinedColumns "$(readlink -f $K)"
  sed -i "s/'title\*'/'title'/g" tests/core/legacy_classes.php tests/core/edit_content.php
  leg legacy_editing --run=main && leg legacy_classes --run=main && plat main && ok "before #829" || no "before #829"
  echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
fi
echo "#### corrected"; use new
leg legacy_editing --run=main && ok "corrected: class and content created" || no "corrected: class and content created"
leg legacy_classes --run=main && ok "corrected: stored again, copied, removed" || no "corrected: stored again, copied, removed"
plat main && ok "corrected: the platform reads them" || no "corrected: the platform reads them"
for r in b d; do leg legacy_editing --run=$r || no "prepare $r"; done
echo "#### nothing to find"; q find-version; q find-fields
echo "#### as released"; use old
leg legacy_classes --run=b --parts=edit && echo "   not red"; state
leg legacy_classes --run=d --parts=copy && echo "   not red"; state
leg legacy_editing --run=c && echo "   not red"; state
echo "#### find"; q find-version; q find-fields
echo "#### repair"; cp var/data_dev.db ../spoiled.db 2>/dev/null
php "$H/sql.php" "$(cat "$H/repair.sql")"; state; q find-version; q find-fields
use new
leg legacy_editing --run=e && ok "after the repair: a new class" || no "after the repair: a new class"
leg legacy_classes --run=b && plat b && ok "after the repair: type b, which could not be stored" || no "after the repair: type b, which could not be stored"
leg legacy_content --run=c; leg legacy_classes --run=c && plat c && ok "after the repair: type c, which was spoiled" || no "after the repair: type c, which was spoiled"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
