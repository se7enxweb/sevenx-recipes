#!/usr/bin/env bash
# im.sh <template> <version> <type> <branch>: a new project on a server without ImageMagick, and both ways to go on
set -u; T=$1 V=$2 W=$3 B=$4; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m"; cd "$HOME/m"; bad=0; N=se7enxweb/$T:$V
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
export DISABLE_V8_COMPILE_CACHE=1 NODE_OPTIONS=--openssl-legacy-provider; unset COMPOSER_NO_AUDIT
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; err 25; }; }; err(){ sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -vE '^ *$|^  - ' | tail -$1 | cut -c1-240; }
sudo docker run -d --name db -p 3306:3306 -e MYSQL_ROOT_PASSWORD=root mariadb:10.11 > /dev/null; export DATABASE_HOST=127.0.0.1 DATABASE_USER=root DATABASE_PASSWORD=root
for i in $(seq 60); do sudo docker exec db mariadb -uroot -proot -e 'SELECT 1' > /dev/null 2>&1 && break; sleep 2; done
echo "ImageMagick here: $(command -v convert magick || echo none)"; [ -e /usr/bin/convert ] && { sudo apt-get remove -y 'imagemagick*' > /dev/null 2>&1; echo "   taken off the test server"; }
use(){ export DATABASE_NAME=$1; sudo docker exec db mariadb -uroot -proot -e "CREATE DATABASE $1 CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci"; run php bin/console ezplatform:install "$W" --no-interaction; must "$1: ezplatform:install $W"; run php bin/console cache:clear; must "$1: cache:clear"; run php bin/console debug:config swiftmailer; grep -E "disable_delivery|delivery_addresses" "$O/x"; run php bin/console cache:clear --env=prod; must "$1: cache:clear, prod"; [ "${ONCE:-}" ] || ! php -m | grep -qi "^redis$" || { ONCE=1; sed -i "s/profiler_storage: local/profiler_storage: redis/" app/config/default_parameters.yml; run php bin/console cache:clear; must "$1: cache:clear with the profiler in redis"; sed -i "s/profiler_storage: redis/profiler_storage: local/" app/config/default_parameters.yml; php bin/console cache:clear > /dev/null 2>&1; }; c=0; php "$H/variation.php" > "$O/x" 2>&1 || c=$?; grep -E '^ ' "$O/x"; [ $c = 0 ] && ok "$1: image variations" || { echo "   $1: image variations, exit $c"; err 6; }; }
stop(){ run composer create-project "$N" $1 --no-interaction --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$T\":\"$V\"}}}"; if [ $c = 0 ]; then echo "   $1: NO STOP without ImageMagick"; else grep -qi 'full path to ImageMagick' "$O/x" && echo "   $1: STOPS for ImageMagick" || { echo "   $1: stops for another reason"; err 20; }; fi; }
( cd "$GITHUB_WORKSPACE/src"; \cp -r "$H/../cl/$B"/. .; git diff --stat; mv .git "$O/git" )
echo "#### without ImageMagick, switched off in the configuration"; stop off; cd off || exit 1
grep -n -A6 'imagemagick:' app/config/ezplatform.yml | grep enabled; sed -i '/^ *imagemagick:/,/path:/{s/enabled: true/enabled: false/;/path:/d}' app/config/ezplatform.yml; grep -n -A6 'imagemagick:' app/config/ezplatform.yml | grep enabled
run composer install --no-interaction; must "off: composer install goes on"; use off; cd ..
echo "#### ImageMagick installed after the stop"; stop inst; (sudo apt-get update && sudo apt-get install -y imagemagick) > "$O/apt" 2>&1 || no apt; ls -l /usr/bin/convert; convert -version | head -1
cd inst || exit 1; run composer install --no-interaction; must "inst: composer install goes on"; use inst
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
