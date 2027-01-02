set -eo pipefail
# PHP 8.4 with OPcache prints the messages of a class it compiles without calling the error handler.
# Only the first request after a server start compiles them, so a second one would hide the fault.
# display_errors as in the php.ini-development of PHP
ini='-d opcache.enable=1 -d display_errors=1 -d error_reporting=-1'
php $ini bin/console cache:clear
php $ini -S 127.0.0.1:8002 -t public > var/server-first.log 2>&1 &
server=$!
for i in $(seq 1 60); do (exec 3<>/dev/tcp/127.0.0.1/8002) 2>/dev/null && break; sleep 1; done
code=$(curl -s -L -o var/first.html -w '%{http_code}' http://127.0.0.1:8002/) || true
kill "$server"
echo "first page: HTTP $code, $(stat -c %s var/first.html) bytes, messages of PHP: $(grep -cE 'Deprecated(</b>)?:' var/first.html || true)"
if [ "$code" != 200 ] || grep -qE 'Deprecated(</b>)?:' var/first.html || ! tail -c 300 var/first.html | grep -q '</html>'; then
    echo "::error::the first page after a server start is not complete"; head -c 1500 var/first.html; exit 1
fi
