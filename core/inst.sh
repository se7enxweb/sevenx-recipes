#!/usr/bin/env bash
# inst.sh <template> <version> <type>: the highest use of memory of the installation and of every command it starts
set -u; T=$1 V=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/ini" "$HOME/m"; cd "$HOME/m"
E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); printf 'auto_prepend_file=%s/peak.php\nmemory_limit=-1\n' "$H" > "$O/ini/peak.ini"
"${E[@]}" composer create-project "se7enxweb/$T:$V" a > "$O/c" 2>&1 < /dev/null || { tail -20 "$O/c"; exit 1; }; cd a
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local; bad=0
m(){ : > "$O/peak"; c=0; "${E[@]}" PEAK="$O/peak" PHP_INI_SCAN_DIR="$SC:$O/ini" php "$@" > "$O/n" 2>&1 < /dev/null || c=$?; echo "== $* (dev), exit $c; every command it started:"; sort -rn "$O/peak" | cut -c1-150 | head -12 | sed 's/^/   /'; [ $c = 0 ] || { bad=1; sed 's/\x1b\[[0-9;]*m//g' "$O/n" | grep -vE '^ *$' | tail -15 | cut -c1-250; }; }
m bin/console exponential:install "$W" --no-interaction; grep -ioE '[0-9]+/[0-9]+ \[[^]]*\] *100%' "$O/n" | tail -1
m bin/console cache:clear; m bin/console exponential:reindex
exit $bad
