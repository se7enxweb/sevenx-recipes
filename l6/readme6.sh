#!/usr/bin/env bash
# readme6.sh legacy|nexus <mode>: a new project of the next version in dev, with exactly the commands of the README, on SQLite
set -u; T=$1 M=$2; H=$(cd "$(dirname "$0")"; pwd); W=$GITHUB_WORKSPACE; O=$RUNNER_TEMP/r; mkdir -p "$O"; bad=0
STOP=1 bash "$H/l6.sh" $T sqlite $M || { echo "::error::FAIL the lock"; exit 1; }
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 COREPACK_ENABLE_DOWNLOAD_PROMPT=0 "$@" < /dev/null; }
python3 -I - "$W/src/README.md" > "$O/block" <<'P'
import re,sys
b=re.search(r'## Installing\n.*?```bash\n(.*?)```',open(sys.argv[1]).read(),re.S)[1]; b=b[b.index('# 2. '):]
for l in b.split('\n'):
    l='' if l.startswith('#') else re.sub(r'\s+#.*$','',l)
    if l.strip(): print(l.rstrip())
P
S=$(grep -m1 -oE 'DATABASE_URL="sqlite:[^"]*"' "$W/src/README.md"); cd "$HOME/plain"
if [ $T = legacy ]; then E composer create-project se7enxweb/exponential-platform-legacy:6.0.0.999 p --repository "{\"type\":\"path\",\"url\":\"$W/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/exponential-platform-legacy\":\"6.0.0.999\"}}}" > "$O/x" 2>&1; echo "create-project: exit $?"; else cp -a "$W/src" p; fi
cd p || { tail -30 "$O/x"; exit 1; }; echo "---- the commands"; cat "$O/block"; echo ----
while IFS= read -r l <&3; do case $l in symfony\ server*) echo "-- replaced: $l"; continue;; esac
  c=0; E bash -c "$l" > "$O/x" 2>&1 || c=$?; echo "== $l: exit $c"; [ $c = 0 ] || { echo "::error::FAIL $l"; bad=1; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -25 | cut -c1-250; }
  case $l in 'cp .env .env.local') { echo "$S"; echo "APP_SECRET=$(openssl rand -hex 32)"; [ $T = nexus ] || printf 'MESSENGER_TRANSPORT_DSN=sync://\nSEARCH_ENGINE=legacy\n'; } >> .env.local; echo "   added: $S";; esac
done 3< "$O/block"
ls var/*.db; grep -hE '^APP_ENV' .env; E php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & sleep 3; A=/admin; [ $T = legacy ] || A=/adminui
for p in / / $A/login /legacy_site/ /legacy_admin/user/login; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); echo "$p $s, $(stat -c %s "$O/page") bytes, $(grep -oE '<title>[^<]*' "$O/page" | head -1)"; [ "$s" = 200 ] && grep -qi '</html>' "$O/page" || { echo "::error::FAIL $p $s"; bad=1; }
 for f in $(grep -oE '(href|src)="/[^"]+\.(css|js)[^"]*"' "$O/page" | cut -d'"' -f2 | sort -u); do s=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8080$f"); [ "$s" = 200 ] || { echo "::error::FAIL $f $s"; bad=1; }; done; done
echo "RESULT README $([ $bad = 0 ] && echo green || echo red)"; exit $bad
