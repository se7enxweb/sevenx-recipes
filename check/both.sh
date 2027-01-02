#!/usr/bin/env bash
# both.sh: the first page and the messages in the log and the debug toolbar, for each variant
H=$(cd "$(dirname "$0")"; pwd); php -v | head -1; n=0
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 "$@" < /dev/null; }
step(){ E bash "$H/step.sh" > "$O/st" 2>&1; echo "$1 | step ends with $?: $(grep -aE '^first page|Session ini' "$O/st" | cut -c1-170 | sort -u | head -2 | tr '\n' ' ')"; }
count(){ for oc in 1 0; do n=$((n+1)); rm -rf var/cache/dev; E php bin/console cache:clear > "$O/cc" 2>&1 || tail -3 "$O/cc"; : > var/log/dev.log; E php -d opcache.enable=$oc -S 127.0.0.1:$((8200+n)) -t public > "$O/srv" 2>&1 & sleep 3
  for i in 1 2; do t=$(curl -s -D - -o "$O/b" "http://127.0.0.1:$((8200+n))/" | tr -d '\r' | awk 'tolower($1)=="x-debug-token:"{print $2}'); q=$(curl -s "http://127.0.0.1:$((8200+n))/_profiler/$t?panel=logger" | tr '\n' ' ' | sed 's/<[^>]*>/ /g; s/  */ /g' | grep -oE 'Deprecations [0-9]+' | head -1)
   echo "$1 | OPcache $oc, page $i: $(stat -c %s "$O/b") bytes, in the page $(grep -cE 'Deprecated(</b>)?:' "$O/b"), debug toolbar: ${q:-no number} (token ${t:-none}), log: $(grep -ciE 'deprecated' var/log/dev.log) lines, of them about parameters $(grep -c 'Implicitly marking' var/log/dev.log), log of PHP: $(grep -c 'Deprecated:' "$O/srv")"; done; done; }
S="E composer dump-autoload --no-scripts"; for f in bin/console public/index.php src/Kernel.php composer.json; do mkdir -p "$O/keep/$(dirname $f)"; cp $f "$O/keep/$f"; done
step published; count published
patch -d vendor/se7enxweb/synergy -p1 < "$H/syn-1-fix.patch"
composer config extra.runtime.error_handler '\Ibexa\Contracts\Core\MVC\Symfony\ErrorHandler\Php82HideDeprecationsErrorHandler'; $S > /dev/null 2>&1; echo "setting: $(grep -c Php82Hide vendor/autoload_runtime.php)"; step "setting+Synergy"; count "setting+Synergy"
cp -r "$O/keep/." .; python3 -I "$H/variant.py" level; $S > /dev/null 2>&1; echo "setting: $(grep -c Php82Hide vendor/autoload_runtime.php)"; step "kernel+Synergy"; count "kernel+Synergy"
E php -d display_errors=1 -d log_errors=1 -d error_log="$O/phplog" bin/console about > "$O/a" 2>&1; echo "console with a log of PHP: exit $?, in the output $(grep -c 'Deprecated:' "$O/a"), in the log $(grep -c 'Deprecated:' "$O/phplog")"
patch -R -d vendor/se7enxweb/synergy -p1 < "$H/syn-1-fix.patch"; step "kernel alone"
cp -r "$O/keep/." .; python3 -I "$H/variant.py" display; php -l src/Kernel.php; $S > /dev/null 2>&1; echo "setting: $(grep -c Php82Hide vendor/autoload_runtime.php)"; step "display off, Synergy as published"; count "display off, Synergy as published"
E php -d display_errors=1 -d log_errors=1 -d error_log="$O/phplog2" bin/console about > "$O/a" 2>&1; echo "console with a log of PHP: exit $?, in the output $(grep -c 'Deprecated:' "$O/a"), in the log $(grep -c 'Deprecated:' "$O/phplog2")"
# a real error in a template and a fatal error are still shown to the developer
sed -i "s#^require_once dirname#// trial\n&#; s#return \$kernel;#if (isset(\$_GET['fatal'])) { \$x = null; \$x->nothing(); } return \$kernel;#" public/index.php; php -l public/index.php; E php -S 127.0.0.1:8300 -t public > /dev/null 2>&1 & sleep 3; curl -s -o "$O/f" -w 'fatal error: %{http_code} %{size_download} bytes, ' 'http://127.0.0.1:8300/?fatal=1'; grep -o -m1 'Call to a member function nothing() on null' "$O/f" | head -1
