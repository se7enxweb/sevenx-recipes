#!/usr/bin/env bash
# languages.sh: exponential-oss with the start location 2: what its content type is, and / with a view for it
set -uo pipefail
u=http://127.0.0.1:8080; db=var/data_dev.db
show() { echo "SHOW $1"; curl -s -D - -o var/x.html $u/ | grep -iE '^(HTTP|location)' | sed 's/^/SHOW   /'; echo "SHOW   $(tr -d '\n' < var/x.html | grep -oE '<title>[^<]{0,170}|<h1[^>]*>[^<]*' | head -n 3 | tr '\n' ' ')"; }
sqlite3 $db "SELECT 'SHOW   location 2:', c.id, c.name, t.identifier, c.section_id FROM ibexa_content c JOIN ibexa_content_type t ON t.id=c.content_type_id AND t.status=0 JOIN ibexa_content_tree l ON l.contentobject_id=c.id WHERE l.node_id=2" || sqlite3 $db "PRAGMA table_info(ibexa_content)"
sqlite3 $db "SELECT 'SHOW   type', identifier FROM ibexa_content_type WHERE status=0"
type=$(sqlite3 $db "SELECT t.identifier FROM ibexa_content c JOIN ibexa_content_type t ON t.id=c.content_type_id AND t.status=0 JOIN ibexa_content_tree l ON l.contentobject_id=c.id WHERE l.node_id=2")
sed -i 's/ger-DE/eng-GB/' config/app/packages/ibexa_siteaccess.yaml
sed -i -E 's/(ngsite\.[a-z_]+\.locations\.tree_root\.id:).*/\1 2/' config/app/server/dev/app.yaml config/app/server/prod.yaml
php bin/console cache:clear -q; show "start location 2"
sed -i "0,/                            - ng_article/s//                            - ${type:-folder}\n                            - ng_article/" config/app/prepends/ibexa/content_view.yaml
git diff config/app/prepends/ibexa/content_view.yaml | grep '^[+-]'
printf '{%% extends nglayouts.layoutTemplate %%}\n\n{%% block content %%}\n    <h1>{{ content.name }}</h1>\n{%% endblock %%}\n' > templates/themes/app/content/views/full/${type:-folder}.html.twig
php bin/console cache:clear -q; show "with a view for ${type:-folder}"
grep -hE 'CRITICAL' var/log/*.log | cut -c1-400 | sort -u | tail -n 4 | sed 's/^/SHOW   log /'
exit 0
