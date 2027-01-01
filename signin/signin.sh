#!/usr/bin/env bash
# signin.sh <label> <port>: where the button and the labels of the sign-in page are
set -uo pipefail
o="$RUNNER_TEMP/signin"; mkdir -p "$o"; f="$o/$1.html"
echo "SHOW $1 $(php -r 'echo PHP_VERSION;') $(curl -s -L -o "$f" -w '%{http_code} %{url_effective}' "http://127.0.0.1:$2/adminui/login") bytes=$(wc -c < "$f")"
for p in se7enxweb/exponential-platform-dxp-admin-ui se7enxweb/ibexa-admin-ui se7enxweb/design-system-twig ibexa/design-system-twig symfony/ux-twig-component; do composer show "$p" 2>/dev/null | grep -E '^versions' | sed "s#^#SHOW $1 $p #"; done
echo "SHOW $1 template classes: $(grep -hoE '"base_template_class"[^,]*' -r var/cache/$1 --include=*.php 2>/dev/null | head -n 1)"
python3 - "$f" "$1" <<'P'
import re,sys
s=open(sys.argv[1],errors='replace').read(); l=sys.argv[2]
d=s.lower().find('<!doctype'); print(f'SHOW {l} doctype at {d}')
fs=[(m.start(),s.find('</form>',m.start())) for m in re.finditer('<form',s)]; print(f'SHOW {l} forms {fs}')
for t in('<button','<label','<input'):
    for m in re.finditer(t,s):
        w='BEFORE DOCTYPE' if m.start()<d else 'in the form' if any(a<m.start()<b for a,b in fs) else 'outside the form'
        print(f'SHOW {l} {t} at {m.start()} {w}:',re.sub(r'\s+',' ',s[m.start():m.start()+110]))
if d>0: print(f'SHOW {l} first characters:',re.sub(r'\s+',' ',s[:300]))
P
