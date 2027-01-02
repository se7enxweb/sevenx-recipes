#!/usr/bin/env bash
# text.sh <repo> <branch> <package:version> <install arguments>: the lines for DATABASE_URL exactly as the corrected README and guide have them
set -u; R=$1 B=$2 P=$3; shift 3; A="$*"; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0
E(){ env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 "$@" < /dev/null; }
U=https://raw.githubusercontent.com/se7enxweb/$R/database-url-in-the-guide-$B
curl -sf "$U/README.md" > "$O/README"; curl -sf "$U/INSTALL.md" > "$O/INSTALL" || curl -sf "$U/doc/INSTALL.md" > "$O/INSTALL"
m=$(grep -m1 -oE 'DATABASE_URL="mysql://user:password@[^"]*"' "$O/README"); g=$(grep -m1 -E '^DATABASE_URL="mysql://your_db_user' "$O/INSTALL"); p=$(grep -m1 -E '^DATABASE_URL="postgresql://your_db_user' "$O/INSTALL")
cd "$HOME/plain"; php -v | head -1; c=0; E composer create-project $P p > "$O/x" 2>&1 || c=$?; echo "create-project $P: exit $c"; grep -E '^Installing se7enxweb/' "$O/x" | head -1; [ $c = 0 ] || { tail -25 "$O/x" | cut -c1-250; exit 1; }; cd p
t(){ [ -n "$2" ] || { [ "$1" = README ] && [ $R = exponential-platform-legacy ] && [ $B = 6.x ] && return; echo "::error::FAIL $1: no such line"; bad=1; return; }
  cp .env .env.local; { echo "APP_SECRET=$(openssl rand -hex 16)"; echo "$2"; } >> .env.local; E php bin/console cache:clear > /dev/null 2>&1; c=0; E php bin/console exponential:install $A > "$O/x" 2>&1 || c=$?
  n=$(eval "$3"); echo "$1: $(echo "$2" | sed 's/:[^:@]*@/:<password>@/'): exit $c, $n tables"; [ $c = 0 ] && [ "$n" -gt 20 ] || { echo "::error::FAIL $1"; bad=1; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -12 | cut -c1-220; }; }
q(){ docker exec db mariadb -N -uroot -proot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$1'"; }
t README "$m" 'q exponential'; t "guide, MySQL/MariaDB" "$g" 'q your_db_name'
t "guide, PostgreSQL" "$p" "docker exec -e PGPASSWORD=your_db_password pg psql -h 127.0.0.1 -U your_db_user -d your_db_name -Atc \"SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='public'\""
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
