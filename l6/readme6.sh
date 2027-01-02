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
if [ $T = nexus ]; then echo "#### the contact form in dev"; DB=$(ls var/*.db | head -1); RC=$RUNNER_TEMP/rcpt.txt; : > "$RC"; chmod 666 "$RC"
  python3 -I - "$DB" <<'P'
import sqlite3,sys
c=sqlite3.connect(sys.argv[1]); r=0
for i,m in(("recipient","you@example.com"),("sender","sender@example.com"),("cc",""),("bcc","")): r+=c.execute("update ibexa_content_field set data_text=?,sort_key_string=? where content_type_field_definition_id in(select id from ibexa_content_type_field_definition where identifier=? and data_type_string in('ezemail','ibexa_email'))",(m,m,i)).rowcount
c.commit(); print(r,"rows have example addresses now")
P
  form(){ E php bin/console cache:clear > /dev/null 2>&1; E php bin/console cache:pool:clear cache.app > /dev/null 2>&1; echo "-- $2"; python3 -I "$H/f345.py" $1 "$DB" "$RC" > "$O/f" 2>&1 && cut -c1-260 "$O/f" || { cut -c1-400 "$O/f" | tail -20; echo "::error::FAIL $2"; bad=1; }; }
  form one-down "as the README leaves it (no mail server set)"
  sudo python3 "$H/sink3.py" "$RC" > "$O/sink" 2>&1 & sleep 2; printf 'MAILER_DSN=smtp://127.0.0.1:25\nMESSENGER_TRANSPORT_DSN=sync://\n' >> .env.local
  form one "with a mail server"; form rules "required fields and formats"
  grep -hE '(CRITICAL|ERROR):' var/log/dev.log | grep -v NotFoundHttp | sed -E 's/[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+/(address)/g; s/^\[[^]]*\]//' | cut -c1-220 | sort | uniq -c | sort -rn | head -6
fi
echo "RESULT README $([ $bad = 0 ] && echo green || echo red)"; exit $bad
