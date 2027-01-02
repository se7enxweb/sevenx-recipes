#!/usr/bin/env bash
# The front page, three pages of the demo it links to, pictures of the front page and the sign-in page of the admin.
set -u
site=http://127.0.0.1:8081
files=http://127.0.0.1:8082
out=$(mktemp -d)
fail=0
check() { # path, text the page has to have
    local code
    code=$(curl -s -L -m 120 -D "$out/headers" -o "$out/page" -w '%{http_code}' "$site$1") || true
    echo "$1: HTTP $code, $(stat -c %s "$out/page") bytes, title: $(tr '\n' ' ' < "$out/page" | grep -oiE '<title>[^<]*' | head -n 1 | cut -c8-120)"
    if [ "$code" != 200 ]; then fail=1; head -c 600 "$out/page"; echo; fi
    if ! grep -qiE "$2" "$out/page"; then echo "  MISSING in $1: $2"; fail=1; fi
    if grep -qi '^x-debug-token' "$out/headers"; then echo "  $1 was answered in development mode"; fail=1; fi
}
check / 'ngl-'
cp "$out/page" "$out/front"
grep -oE 'href="/[a-zA-Z][^"#?]*"' "$out/front" | cut -d'"' -f2 \
    | grep -vE '^/(assets|bundles|build|var|adminui|legacy|_|user|login|search|rss)|\.[a-z0-9]{2,5}$' | sort -u > "$out/links"
echo "links on the front page: $(wc -l < "$out/links")"
# Every page the front page links to: the status, where it ends, and how large it is
: > "$out/own"
while read -r path; do
    read -r code end <<< "$(curl -s -L -m 120 -o "$out/page" -w '%{http_code} %{url_effective}' "$site$path")"
    note=''
    if [ "$code" != 200 ]; then fail=1; note='  FAILED'; fi
    if [ "$end" != "$site$path" ]; then note="$note  ends at ${end#"$site"}"
    elif cmp -s "$out/page" "$out/front"; then note="$note  same as the front page"
    elif [ "$code" = 200 ]; then echo "$path" >> "$out/own"; fi
    echo "linked: $path: HTTP $code, $(stat -c %s "$out/page") bytes$note"
done < "$out/links"
echo "pages of their own: $(wc -l < "$out/own")"
# Articles lie deeper than the pages of the menu
grep -v '^/content/' "$out/own" | awk -F/ '{print NF, $0}' | sort -k1,1nr -k2 | head -n 3 | cut -d' ' -f2 > "$out/three"
if [ "$(wc -l < "$out/three")" -lt 3 ]; then echo 'fewer than three pages are linked'; fail=1; fi
while read -r path; do check "$path" '<h1'; done < "$out/three"
pictures=0
for picture in $(grep -oE '(src|srcset|data-src)="/var/[^" ]+' "$out/front" | cut -d'"' -f2 | sort -u | head -n 5); do
    echo "$picture: $(curl -s -m 60 -o "$out/picture" -w 'HTTP %{http_code}, %{content_type}, %{size_download} bytes' "$files$picture")"
    case $(file -b --mime-type "$out/picture") in image/*) pictures=$((pictures + 1)) ;; *) fail=1 ;; esac
done
echo "pictures of the front page: $pictures"
[ "$pictures" -gt 0 ] || fail=1
check /adminui/login 'type="password"'
exit $fail
