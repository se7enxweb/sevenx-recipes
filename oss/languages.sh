#!/usr/bin/env bash
# languages.sh: exponential-oss with the start location 2, without and with the rule for the start page
set -uo pipefail
u=http://127.0.0.1:8080
show() { echo "SHOW $1"; for p in / /content/view/full/2; do curl -s -D - -o var/x.html $u$p | grep -iE '^(HTTP|location)' | sed "s#^#SHOW   $p #"; echo "SHOW   $(tr -d '\n' < var/x.html | grep -oE '<title>[^<]{0,170}|<h1[^>]*>[^<]*' | head -n 2 | tr '\n' ' ')"; done; }
sed -i 's/ger-DE/eng-GB/' config/app/packages/ibexa_siteaccess.yaml
sed -i -E 's/(ngsite\.[a-z_]+\.locations\.tree_root\.id:).*/\1 2/' config/app/server/dev/app.yaml config/app/server/prod.yaml
php bin/console cache:clear -q; show "delivered rules"
line=6.x; grep -q '"se7enxweb/exponential-platform-dxp-core": "^5' composer.json && line=1.3.0.x; echo "SHOW line $line"
cp -r "$GITHUB_WORKSPACE/trial/sp/$line/." .
php bin/console cache:clear -q; show "with the rule for the start page"
grep -hE 'CRITICAL' var/log/*.log | cut -c1-300 | sort -u | tail -n 4 | sed 's/^/SHOW   log /'
exit 0
