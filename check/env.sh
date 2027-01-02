#!/usr/bin/env bash
# env.sh <package:version> <install arguments>: which .env a new project gets, and what the database lines of the README do
set -u; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; cd "$HOME/plain" || exit 1
E(){ env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 "$@" < /dev/null; }
show(){ grep -hnE '^#* ?DATABASE_[A-Z]+=|^APP_ENV|^MESSENGER_TRANSPORT_DSN' "$1" | sed -E 's#://[^@ ]*@#://<user>@#; s/(PASSWORD)=.*/\1=<value>/' | cut -c1-120; }
db(){ docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e "$1"; }
inst(){ c=0; E php bin/console exponential:install $A > "$O/x" 2>&1 || c=$?; echo "   exponential:install $A: exit $c; tables in MariaDB: $(db "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='exponential'"); SQLite files: $(ls var/*.db 2>/dev/null | tr '\n' ' ')"; [ $c = 0 ] || sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -iE 'SQLSTATE|refused|denied|exception|error' | head -4 | cut -c1-200; }
P=$1; shift; A="$*"; php -v | head -1; c=0; E composer create-project $P p > "$O/x" 2>&1 || c=$?; echo "create-project $P: exit $c"; grep -E '^Installing se7enxweb/' "$O/x" | head -1; [ $c = 0 ] || { tail -25 "$O/x" | cut -c1-250; exit 1; }; cd p
ls -a | grep '^\.env'; for f in .env .env.local; do [ -f $f ] && { echo "---- $f of a new project"; show $f; }; done
K=$(openssl rand -hex 16); cp .env "$O/env"; fresh(){ cp "$O/env" .env.local; sed -i "s/^APP_SECRET=.*/APP_SECRET=$K/" .env.local; db 'DROP DATABASE IF EXISTS exponential; CREATE DATABASE exponential CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci'; E php bin/console cache:clear > /dev/null 2>&1; }
echo "#### MySQL/MariaDB as the README says: DATABASE_HOST, NAME, USER, PASSWORD"; fresh
for x in HOST=127.0.0.1 NAME=exponential USER=root PASSWORD=root; do k=DATABASE_${x%%=*}; grep -q "^$k=" .env.local && sed -i "s|^$k=.*|$k=${x#*=}|" .env.local || echo "$k=${x#*=}" >> .env.local; done; inst
echo "#### MariaDB with DATABASE_URL"; fresh; r=$(db 'SELECT VERSION()' | grep -oE '^[0-9.]+'); echo "DATABASE_URL=\"mysql://root:root@127.0.0.1:3306/exponential?serverVersion=mariadb-$r&charset=utf8mb4\"" >> .env.local; inst
echo "#### SQLite with DATABASE_URL and MESSENGER_TRANSPORT_DSN"; fresh; printf 'DATABASE_URL="sqlite:///%%kernel.project_dir%%/var/data_%%kernel.environment%%.db"\nMESSENGER_TRANSPORT_DSN=sync://\n' >> .env.local; inst; echo done
