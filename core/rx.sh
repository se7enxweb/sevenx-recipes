#!/usr/bin/env bash
# rx.sh <template> <version> <type>: memory and search index of the installation and of the reindex, before and after the correction
set -u; T=$1 V=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/ini" "$HOME/m"; cd "$HOME/m"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); printf 'auto_prepend_file=%s/peak.php\nmemory_limit=-1\n' "$H" > "$O/ini/peak.ini"
"${E[@]}" composer create-project "se7enxweb/$T:$V" a > "$O/c" 2>&1 < /dev/null || { tail -20 "$O/c"; exit 1; }; cd a; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
m(){ : > "$O/peak"; c=0; S=$SECONDS; "${E[@]}" PEAK="$O/peak" PHP_INI_SCAN_DIR="$SC:$O/ini" php "$@" > "$O/n" 2>&1 < /dev/null || c=$?; echo "== $* (dev), exit $c, $((SECONDS-S)) s"; sort -rn "$O/peak" | cut -c1-130 | head -6 | sed 's/^/   /'; [ $c = 0 ] || { no "$*"; sed 's/\x1b\[[0-9;]*m//g' "$O/n" | grep -vE '^ *$' | tail -15 | cut -c1-250; }; }
rows(){ sqlite3 var/data.db ".tables %search%" | tr -s ' ' '\n' | grep . | sort > "$O/t"; while read t; do echo "## $t"; sqlite3 var/data.db "SELECT * FROM $t" | sort; done < "$O/t" > "$O/$1.rows"; echo "   $1: $(grep -vc '^##' "$O/$1.rows") rows in $(wc -l < "$O/t") tables ($(tr '\n' ' ' < "$O/t"))"; }
round(){ echo "######## $1"; m bin/console exponential:install "$W" --no-interaction; rows "$1-install"; m bin/console exponential:reindex; rows "$1-reindex"; }
round before; mv var/data.db "$O/before.db"
( cd vendor/se7enxweb/exponential-platform-dxp-core && patch -p1 < "$H/queries.diff" ) && ok "the correction" || no "the correction"; "${E[@]}" php -d memory_limit=-1 bin/console cache:clear > "$O/n" 2>&1 && ok cache:clear || { no cache:clear; tail -15 "$O/n"; }
round after
for k in install reindex; do [ "$(grep -vc '^##' "$O/before-$k.rows")" -gt 1000 ] && cmp "$O/before-$k.rows" "$O/after-$k.rows" && ok "the same rows of the search index after the $k" || { no "the rows after the $k differ: $(diff "$O/before-$k.rows" "$O/after-$k.rows" | grep -c '^[<>]')"; diff "$O/before-$k.rows" "$O/after-$k.rows" | head -12; }; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
