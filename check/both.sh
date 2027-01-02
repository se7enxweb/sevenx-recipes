#!/usr/bin/env bash
# both.sh: the new step of the installation tests, before, with each part, and with everything
S(){ echo "-- $1"; env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 bash "$H/step.sh" > "$O/st" 2>&1 < /dev/null; echo "step ends with $?"; grep -aE '^first page|::error|Session ini' "$O/st" | cut -c1-200 | sort -u | head -4; sleep 1; }
H=$(cd "$(dirname "$0")"; pwd); php -v | head -1; S before
patch -p1 < "$H/tpl-$V.patch" && composer dump-autoload --no-scripts > /dev/null 2>&1; grep -c Php82Hide vendor/autoload_runtime.php; S "the template"
patch -d vendor/se7enxweb/synergy -p1 < "$H/syn-1-fix.patch"; S "the template and Synergy"; S "the same once more"
patch -R -p1 < "$H/tpl-$V.patch" > /dev/null; composer dump-autoload --no-scripts > /dev/null 2>&1; S "only Synergy"
