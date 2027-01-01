#!/usr/bin/env bash
# languages.sh: pages of a project installed with exponential-oss, before and after its settings name only what is installed
set -uo pipefail
P="$GITHUB_WORKSPACE/trial/files/tests/DualKernel/admin_pages.php"; u=http://127.0.0.1:8080
sqlite3 var/data_dev.db "SELECT 'language', locale FROM $(sqlite3 var/data_dev.db "SELECT name FROM sqlite_master WHERE name IN ('ibexa_content_language','ezcontent_language')")"
show() { for p in / /legacy_site/ /legacy_admin/user/login; do echo "$1 $p HTTP $(curl -s -L -o var/x.html -w '%{http_code}' $u$p) $(grep -oE '<title>[^<]{0,170}' var/x.html | head -n 1)"; done; }
if php $P $u /adminui /dashboard; then echo "RESULT before: passed"; else echo "RESULT before: failed"; fi
show before
sed -i 's/ger-DE/eng-GB/' config/app/packages/ibexa_siteaccess.yaml
sed -i -E 's/(ngsite\.[a-z_]+\.locations\.tree_root\.id:).*/\1 2/' config/app/server/dev/app.yaml config/app/server/prod.yaml
grep -n 'tree_root.id:' config/app/server/dev/app.yaml
php bin/console cache:clear
show after
php $P $u /adminui /dashboard /nglayouts/admin/mappings/list /nglayouts/admin/layouts/list /nglayouts/admin/shared_layouts/list; r=$?
[ $r = 0 ] && echo "RESULT after: passed" || echo "RESULT after: failed"
exit $r
