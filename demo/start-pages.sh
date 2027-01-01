#!/usr/bin/env bash
# start-pages.sh: the media demo without and with the rule for the start page; the start pages have to keep their own view
set -uo pipefail
u=http://127.0.0.1:8080; db=var/data_dev.db; w="$RUNNER_TEMP/pages"; mkdir -p "$w"; bad=0
t=ibexa_content_tree; c=ibexa_content; k=ibexa_content_type
if [ "$(sqlite3 $db "SELECT COUNT(*) FROM sqlite_master WHERE name='$t'")" = 0 ]; then t=ezcontentobject_tree; c=ezcontentobject; k=ezcontentclass; fi
ty=$(sqlite3 $db "SELECT name FROM pragma_table_info('$c') WHERE name IN ('contentclass_id','content_type_id')")
echo "SHOW locations $(grep -h 'tree_root' config/app/server/dev/app.yaml | tr -s ' ' | tr '\n' ' ')"
sqlite3 -separator ' ' $db "SELECT t.node_id, k.identifier, c.name FROM $t t JOIN $c c ON c.id=t.contentobject_id JOIN $k k ON k.id=c.$ty WHERE t.node_id IN (2,385,386)" | sed 's/^/SHOW item /'
for root in 385 386; do sqlite3 -separator ' ' $db "SELECT c.id, t.node_id, k.identifier FROM $t t JOIN $c c ON c.id=t.contentobject_id JOIN $k k ON k.id=c.$ty WHERE t.path_string LIKE '%/$root/%' GROUP BY t.node_id ORDER BY t.node_id" > "$w/list-$root"; echo "SHOW $(wc -l < "$w/list-$root") locations below $root"; done
plain() { sed -E '/sf-toolbar|sfwdt|_wdt/d; s/nonce="[^"]*"//g; s/value="[A-Za-z0-9_.-]{20,}"//g; s/[0-9a-f]{6,}//g; s/[?&]_hash=[^"&]*//g' "$1"; }
pass() { # <label>
  mkdir -p "$w/$1"; : > "$w/$1/status"
  for sa in fh_eng bold_eng bold_ger; do
    r=$(curl -s -H "X-Siteaccess: $sa" -o "$w/$1/$sa.html" -w '%{http_code} %{redirect_url}' $u/); plain "$w/$1/$sa.html" > "$w/$1/$sa.txt"
    echo "SHOW $1 $sa / $r bytes=$(wc -c < "$w/$1/$sa.html") $(tr -d '\n' < "$w/$1/$sa.html" | grep -oE '<title>[^<]{0,100}' | head -n 1)"
  done
  for x in fh_eng:385 bold_eng:386 bold_ger:386; do while read -r id node type; do
    echo "${x%:*} $node $type $(curl -s -H "X-Siteaccess: ${x%:*}" -o /dev/null -w '%{http_code} %{redirect_url}' "$u/view/content/$id/full/1/$node" < /dev/null)" >> "$w/$1/status"
  done < "$w/list-${x#*:}"; done
  echo "SHOW $1 answers: $(awk '{print $4}' "$w/$1/status" | sort | uniq -c | tr -s ' \n' ' ')"
}
pass before; pass again
line=6.x; grep -q '"se7enxweb/exponential-platform-dxp-core": "^5' composer.json && line=1.3.0.x; echo "SHOW line $line"
cp -r "$GITHUB_WORKSPACE/trial/sp/$line/." .; git status --porcelain config/app/prepends templates/themes/app/content | sed 's/^/SHOW changed /'
php bin/console cache:clear -q || bad=1
php bin/console debug:config ibexa 2>/dev/null | grep -c start_page | sed 's/^/SHOW rule in the configuration: /'
pass with
for sa in fh_eng bold_eng bold_ger; do
  echo "SHOW $sa lines that differ: without the rule twice $(diff "$w/before/$sa.txt" "$w/again/$sa.txt" | grep -c '^[<>]'), without and with $(diff "$w/again/$sa.txt" "$w/with/$sa.txt" | grep -c '^[<>]')"
  diff "$w/again/$sa.txt" "$w/with/$sa.txt" | cut -c1-200 | head -n 6 | sed 's/^/SHOW   /'
  [ "$(wc -c < "$w/with/$sa.html")" -gt 5000 ] || { echo "SHOW FAIL $sa is not its own start page"; bad=1; }
done
if diff "$w/again/status" "$w/with/status" > "$w/status.diff"; then echo "SHOW PASS every location answers as before"; else echo "SHOW FAIL locations answer differently"; head -n 12 "$w/status.diff" | sed 's/^/SHOW   /'; bad=1; fi
grep ' 30[12] ' "$w/with/status" | awk '{print $3,$4,$5}' | sort | uniq -c | head -n 8 | sed 's/^/SHOW redirected as before /'
exit $bad
