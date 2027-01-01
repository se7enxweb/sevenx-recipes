#!/usr/bin/env bash
# embed.sh <base URL> <label>: opens the demo content with embedded content in its rich text (SQLite)
set -euo pipefail
db=var/data_dev.db; o="$RUNNER_TEMP/embed/$2"; mkdir -p "$o"
p=ibexa_content; f=ibexa_content_field; t=ibexa_content_tree
if [ "$(sqlite3 $db "SELECT COUNT(*) FROM sqlite_master WHERE name='$f'")" = 0 ]; then p=ezcontentobject; f=ezcontentobject_attribute; t=ezcontentobject_tree; fi
n=$(cat var/log/*.log 2>/dev/null | wc -l)
sqlite3 -separator ' ' $db "SELECT DISTINCT c.id, t.main_node_id FROM $p c JOIN $f a ON a.contentobject_id=c.id AND a.version=c.current_version JOIN $t t ON t.contentobject_id=c.id AND t.node_id=t.main_node_id WHERE a.data_text LIKE '%<ezembed%' ORDER BY c.id" > "$o/list"
echo "$2: $(wc -l < "$o/list") items"
while read -r id node; do
  c=$(curl -s -L -o "$o/$id.html" -w '%{http_code} %{url_effective}' "$1/view/content/$id/full/1/$node" < /dev/null)
  echo "$2 $id $c bytes=$(wc -c < "$o/$id.html") embed=$(grep -oE 'view-type-embed[a-z-]*|ng-view-embed|class="[^"]*embed[^"]*"' "$o/$id.html" | wc -l)"
done < "$o/list"
echo "$2 errors in the log: $(cat var/log/*.log | tail -n +$((n+1)) | grep -cE '_content:embedAction' || true)"
cat var/log/*.log | tail -n +$((n+1)) | grep -E '_content:embedAction' | cut -c1-420 | sort -u -k2 | head -n 3 || true
