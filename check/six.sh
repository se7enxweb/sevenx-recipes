#!/usr/bin/env bash
# six.sh create|clone: Nexus 6 as published, in dev, with the commands of the README, on SQLite
set -u; M=$1; V=6.0.0.6; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; cd "$HOME/plain" || exit 1; bad=0; U=https://github.com/se7enxweb/exponential-platform-nexus
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 COREPACK_ENABLE_DOWNLOAD_PROMPT=0 "$@" < /dev/null; }
php -v | head -1; node -v
if [ $M = create ]; then E composer create-project se7enxweb/exponential-platform-nexus nexus > "$O/x" 2>&1; c=$?; else E git clone -q -b 6.x $U.git nexus > "$O/x" 2>&1; c=$?; fi
echo "== $M: exit $c"; [ $c = 0 ] || { echo "::error::FAIL $M"; bad=1; tail -30 "$O/x"; }; grep -E '^Installing se7enxweb/exponential-platform|advisor|abandoned|PHP Deprecated|PHP Warning' "$O/x" | sort | uniq -c | head; cd nexus || exit 1
[ $M = create ] && { grep -qE "^Installing se7enxweb/exponential-platform-nexus \(v?$V\)" "$O/x" || { echo "::error::FAIL version"; bad=1; }; } || git log -1 --format='6.x is %H'
python3 -I - > "$O/block" <<'P'
import re
b=re.search(r'## Installing\n.*?```bash\n(.*?)```',open('README.md').read(),re.S)[1]; b=b[b.index('# 2. '):]
for l in b.split('\n'):
    l='' if l.startswith('#') else re.sub(r'\s+#.*$','',l)
    if l.strip(): print(l.rstrip())
P
S=$(grep -m1 -oE 'DATABASE_URL="sqlite:[^"]*"' README.md)
while IFS= read -r l <&3; do case $l in symfony\ server*) echo "-- replaced: $l"; continue;; esac
  c=0; E bash -c "$l" > "$O/x" 2>&1 || c=$?; echo "== $l: exit $c"; [ $c = 0 ] || { echo "::error::FAIL $l"; bad=1; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -25 | cut -c1-250; }
  [ "$l" = 'cp .env .env.local' ] && { echo "$S"; echo "APP_SECRET=$(openssl rand -hex 32)"; } >> .env.local
done 3< "$O/block"
ls var/*.db; grep -hE '^APP_ENV' .env; E php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & sleep 3
for p in / / /bold_eng/ /adminui/login /nglayouts/admin /legacy_site/ /legacy_admin/user/login; do s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); echo "$p $s, $(stat -c %s "$O/page") bytes, messages of PHP $(grep -cE '(Deprecated|Warning|Notice)(</b>)?:' "$O/page"), $(grep -oE '<title>[^<]*' "$O/page" | head -1)"
 sed 's/<[^>]*>/ /g' "$O/page" | grep -E '(Deprecated|Warning|Notice) *:' | tr -s ' ' | cut -c1-400 | head -3
 [ "$s" = 200 ] && grep -qi '</html>' "$O/page" || { echo "::error::FAIL $p $s"; bad=1; }; grep -qE 'googletagmanager\.com|google-analytics\.com' "$O/page" && { echo "::error::FAIL $p statistics"; bad=1; }
 for f in $(grep -oE '(href|src)="/[^"]+\.(css|js)[^"]*"' "$O/page" | cut -d'"' -f2 | sort -u); do s=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8080$f"); [ "$s" = 200 ] || { echo "::error::FAIL $f $s"; bad=1; }; done; done
mkdir -p "$RUNNER_TEMP/pw"; (cd "$RUNNER_TEMP/pw" && npm init -y > /dev/null && npm install playwright > /dev/null 2>&1 && npx playwright install --with-deps chromium > /dev/null 2>&1)
NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$GITHUB_WORKSPACE/trial/check/admin.js" || { echo "::error::FAIL administration"; bad=1; }
grep -hE '(CRITICAL|ERROR):' var/log/dev.log | grep -v NotFoundHttp | sed -E 's/^\[[^]]*\]//; s/[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+/(address)/g' | cut -c1-200 | sort | uniq -c | sort -rn | head -5
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
