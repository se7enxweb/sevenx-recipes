#!/usr/bin/env bash
# ini.sh <template> <version> <type>: memory_limit = 2G in the php.ini of the command line, or in a folder of one's own, and then only the plain commands
set -u; T=$1 V=$2 W=$3; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m" "$HOME/php-settings"; cd "$HOME/m"; bad=0; N=se7enxweb/$T:$V
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8)
plain(){ echo "== $*"; c=0; "${E[@]}" "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c, memory errors: $(grep -c 'Allowed memory' "$O/x"), scripts of Composer: $(grep -c 'Executing script.*\[OK\]' "$O/x") OK, $(grep -c 'Executing script.*\[KO\]' "$O/x") failed"; [ $c = 0 ] && ok "$*" || { no "$*"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -vE '^ *$|^  - ' | tail -20 | cut -c1-250; }; }
F=$("${E[@]}" php --ini | sed -n 's/^Loaded Configuration File: *//p' | tr -d '"'); echo "php --ini names: $F"; [ -f "$F" ] || { echo "::error::no php.ini"; exit 1; }
limit(){ sudo sed -i -E '/^ *;? *memory_limit *=/d' "$F"; echo "memory_limit = $1" | sudo tee -a "$F" > /dev/null; grep -rl '^ *memory_limit' "$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;')" 2>/dev/null | while read x; do sudo sed -i -E '/^ *memory_limit/d' "$x"; echo "   (the test server had another one in $x)"; done; echo "#### php.ini: memory_limit $("${E[@]}" php -r 'echo ini_get("memory_limit");')";; [ "$("${E[@]}" php -r 'echo ini_get("memory_limit");')" = "$1" ] || { echo "::error::the setting $1 is not in force"; exit 1; }; }
list(){ ( cd "$1"; find . -path ./var/cache -prune -o -path ./var/log -prune -o -path ./vendor/composer -prune -o -print | sort > "$O/$1.list"; grep -rhoE '^[A-Z_]+=' .env .env.local 2>/dev/null | sort -u > "$O/$1.env" ); echo "   $1: $(wc -l < "$O/$1.list") files and folders"; }
same(){ diff "$O/$1.list" "$O/$2.list" > "$O/d" && diff "$O/$1.env" "$O/$2.env" >> "$O/d" && ok "$2 has the same files as $1" || { no "$2 differs from $1: $(grep -c '^[<>]' "$O/d") lines"; head -20 "$O/d"; }; }
use(){ cd "$1"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local; plain php bin/console exponential:install "$W" --no-interaction; plain php bin/console cache:clear; plain php bin/console exponential:reindex; cd ..; }
limit -1; plain composer create-project "$N" a; list a
limit 2G; plain composer create-project "$N" b; list b; same a b; use b
limit 128M; echo "== the project that stopped for lack of memory"; "${E[@]}" composer create-project "$N" d > "$O/x" 2>&1 < /dev/null && no "it did not stop" || echo "   stopped, memory errors: $(grep -c 'Allowed memory' "$O/x")"
limit 2G; cd d; plain composer install; cd ..; list d; same a d; use d
limit 128M; echo 'memory_limit = 2G' > "$HOME/php-settings/memory.ini"; E+=(PHP_INI_SCAN_DIR=":$HOME/php-settings"); echo "#### a folder of one's own: memory_limit $("${E[@]}" php -r 'echo ini_get("memory_limit");'), pdo_sqlite still loaded: $("${E[@]}" php -m | grep -c pdo_sqlite)"
plain composer create-project "$N" c; list c; same a c; use c
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
