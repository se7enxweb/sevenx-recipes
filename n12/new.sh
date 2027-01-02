#!/usr/bin/env bash
# new.sh clone|create <memory> sqlite|mariadb: a new project in the default environment, with exactly the steps of the README
set -u; M=$1 L=$2 B=$3; . "$(dirname "$0")/lib.sh"; php -v | head -1; mem $L; cp "$W/lock/composer.lock" "$W/src/composer.lock"; cd "$HOME/plain"; [ $B = mariadb ] && maria
if [ $M = clone ]; then git -C "$W/src" -c user.name=ci -c user.email=ci@example.com commit -qam lock; git clone -q "$W/src" p; cd p; must composer install
else E composer create-project "se7enxweb/$N:1.2.0.999" p --repository "{\"type\":\"path\",\"url\":\"$W/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"1.2.0.999\"}}}" > "$O/x" 2>&1; c=$?; echo "== composer create-project: exit $c"
  cd p || { tell; exit 1; }; if [ $c != 0 ]; then [ $L = 2G ] && no "create-project" || echo "expected with $L?"; grep -iE 'memory|not up to date' "$O/x" | head -4 | cut -c1-250; [ $L = 2G ] && tell; fi
  if [ $L != 2G ]; then echo "#### as the note says: 2G, then composer install in the folder of the project"; mem 2G; must composer install; fi; fi
grep -iE 'advisor|lock file is not' "$O/x" | sort -u | head -4
python3 -I "$H/block.py" README.md > "$O/block"
while IFS= read -r l <&3; do case $l in source*nvm*|symfony\ server*) echo "-- replaced: $l"; continue;; chown*) echo "-- left out: $l"; continue;; chmod*) [ $B = sqlite ] || continue;; sed*) [ $B = mariadb ] && { l='cp .env .env.local'; };; esac
  must bash -c "$l"; case $l in sed*|cp\ .env*) sed -i "s/^APP_SECRET=.*/APP_SECRET=$(openssl rand -hex 32)/" .env.local; [ $B = mariadb ] && sed -i "s|^DATABASE_URL=.*|DATABASE_URL=\"${X//&/\\&}\"|" .env.local;; esac
done 3< "$O/block"
database; [ $B = mariadb ] && index "mysql://root:root@127.0.0.1:3306/exponential" || index sqlite
pages "new project"; [ $L = 2G ] || pages "pages with $L" "-d memory_limit=$L"; signin
if [[ $(php -r 'echo PHP_VERSION;') = 8.4.* ]]; then bash -e "$H/step84.sh" > "$O/x" 2>&1 && ok "first page, php.ini-development" || { no "first page, php.ini-development"; tell; }; grep -E '^(cache:clear|first page)' "$O/x"; fi; end
