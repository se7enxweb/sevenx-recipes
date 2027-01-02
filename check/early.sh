#!/usr/bin/env bash
# early.sh: where the messages go that PHP prints before the error handler exists (every level reported, as in php.ini-development)
H=$(cd "$(dirname "$0")"; pwd); php -v | head -1; ini='-d opcache.enable=1 -d display_errors=1 -d log_errors=1 -d error_reporting=-1'
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 "$@" < /dev/null; }
c(){ [ -f "$1" ] && grep -cE "$2" "$1" || [ -f "$1" ] || echo "no file"; }
t(){ n=$((n+1)); for l in file none; do a=; [ $l = file ] && a="-d error_log=$O/c$n.log"
   E php $ini $a bin/console cache:clear > "$O/c$n.out" 2> "$O/c$n.err"; echo "$1 | cache:clear, error_log $l: exit $?, output $(c "$O/c$n.out" 'Deprecated:'), stderr $(c "$O/c$n.err" 'Deprecated:'), log $(c "$O/c$n.log" 'Deprecated:')"; done
 E php $ini -d error_log="$O/w$n.log" -S 127.0.0.1:$((8400+n)) -t public > /dev/null 2>&1 & sleep 3
 code=$(curl -s -L -o "$O/p" -w '%{http_code}' "http://127.0.0.1:$((8400+n))/"); echo "$1 | first page: HTTP $code, $(stat -c %s "$O/p") bytes, in the page $(c "$O/p" 'Deprecated(</b>)?:'), log $(c "$O/w$n.log" 'Deprecated:'), of them Sentry $(c "$O/w$n.log" 'Deprecated:.*[Ss]entry')"; }
n=0; t published
python3 -I "$H/variant.py" display; php -l src/Kernel.php; E composer dump-autoload --no-scripts > /dev/null 2>&1; echo "setting: $(grep -c Php82Hide vendor/autoload_runtime.php)"; t "display off"
E php $ini bin/console no:such > "$O/x" 2>&1; echo "unknown command: exit $?, $(grep -c 'not defined' "$O/x") line(s) of the message shown"
sed -i "s#return new Application#\$x = null; \$x->nothing(); return new Application#" bin/console; php -l bin/console; E php $ini bin/console about > "$O/x" 2>&1; echo "error in the console: exit $?, shown $(grep -c 'nothing() on null' "$O/x")"
echo RESULT green
