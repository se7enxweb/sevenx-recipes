#!/usr/bin/env bash
# languages.sh: exponential-oss, first only the languages are changed, then the start locations
set -uo pipefail
P="$GITHUB_WORKSPACE/trial/files/tests/DualKernel/admin_pages.php"; u=http://127.0.0.1:8080
show() { echo "SHOW $1"; curl -s -D - -o var/x.html $u/ | grep -iE '^(HTTP|location|x-debug-token-link)' | sed 's/^/SHOW   /'; echo "SHOW   $(grep -oE '<title>[^<]{0,170}' var/x.html | head -n 1)"; }
show "as delivered"
sed -i 's/ger-DE/eng-GB/' config/app/packages/ibexa_siteaccess.yaml
php bin/console cache:clear -q; show "languages changed"
php $P $u /adminui /dashboard && echo "RESULT languages only: passed" || echo "RESULT languages only: failed"
sed -i -E 's/(ngsite\.[a-z_]+\.locations\.tree_root\.id:).*/\1 2/' config/app/server/dev/app.yaml config/app/server/prod.yaml
php bin/console cache:clear -q; n=$(cat var/log/*.log | wc -l); show "start locations changed"
cat var/log/*.log | tail -n +$((n+1)) | grep -iE 'matched route|exception|denied|fallback|legacy' | cut -c1-500 | head -n 15 | sed 's/^/SHOW   log /'
sqlite3 var/data_dev.db "SELECT 'SHOW   policy', p.* FROM ezpolicy p JOIN ezrole r ON r.id=p.role_id WHERE r.name='Anonymous'" 2>/dev/null || sqlite3 var/data_dev.db "SELECT 'SHOW   policy', p.* FROM ibexa_policy p JOIN ibexa_role r ON r.id=p.role_id WHERE r.name='Anonymous'"
