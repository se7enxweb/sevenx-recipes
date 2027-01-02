#!/usr/bin/env bash
# im.sh <template> <version> <type>: the customer's plain command in development, without ImageMagick (both ways to go on) and with it
set -u; T=$1 V=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m"; cd "$HOME/m"; bad=0; X=(DISABLE_V8_COMPILE_CACHE=1 NODE_OPTIONS=--openssl-legacy-provider) # as in the note
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
E=("${X[@]}" HOME="$HOME" PATH="$PATH" LANG=C.UTF-8); err(){ sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -vE '^ *$|^  - |Deprecated' | tail -$1 | cut -c1-300; }
plain(){ echo "== $*"; c=0; env -i "${E[@]}" "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; err 30; }; }
sudo docker run -d --name db -p 3306:3306 -e MYSQL_ROOT_PASSWORD=root mariadb:10.11 > /dev/null
for i in $(seq 60); do sudo docker exec db mariadb -uroot -proot -e 'SELECT 1' > /dev/null 2>&1 && break; sleep 2; done
echo "the environment of the commands:"; env -i "${E[@]}" env | cut -c1-100; php -v | head -1; node -v; echo "redis, imagick: $(php -m | grep -ciE '^(redis|imagick)$')"
git -C "$GITHUB_WORKSPACE/src" log -1 --format='the template: %H'; mv "$GITHUB_WORKSPACE/src/.git" "$O/git"
echo "ImageMagick here: $(command -v convert magick || echo none)"; [ -e /usr/bin/convert ] && { sudo apt-get remove -y 'imagemagick*' > /dev/null 2>&1; echo "   taken off the test server"; }
new(){ plain composer create-project "se7enxweb/$T:$V" $1 --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$T\":\"$V\"}}}"; }
stop(){ new $1; if [ $c = 0 ]; then echo "   $1: NO STOP without ImageMagick"; else grep -qi 'full path to ImageMagick' "$O/x" && echo "   $1: STOPS for ImageMagick" || { no "$1: stops for another reason"; err 40; }; fi; }
pics(){ c=0; env -i "${E[@]}" php "$H/variation.php" > "$O/x" 2>&1 || c=$?; grep -E '^ ' "$O/x" | head -6; if [ $c = 0 ]; then ok "$1: image variations"; elif [ "${2:-}" = soft ]; then echo "   $1: image variations, exit $c"; err 3; else no "$1: image variations"; err 6; fi; }
use(){ grep -nE 'database_(host|user|password|name|driver)|imagemagick' app/config/parameters.yml
  sudo docker exec db mariadb -uroot -proot -e "CREATE DATABASE $1 CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci"
  E=("${X[@]}" HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 DATABASE_HOST=127.0.0.1 DATABASE_USER=root DATABASE_PASSWORD=root DATABASE_NAME=$1)
  plain php bin/console ezplatform:install "$W" --no-interaction; must "$1: ezplatform:install $W"; for e in dev prod; do plain php bin/console cache:clear --env=$e; must "$1: cache:clear, $e"; done
  plain php bin/console debug:config swiftmailer; grep -E 'disable_delivery|delivery_addresses' "$O/x"
  pics "$1, as delivered (PHP without imagick)" soft
  sed -i "s/^parameters:/&\n    liip_imagine_driver: gd/" app/config/parameters.yml; plain php bin/console cache:clear --env=prod; must "$1: cache:clear with the driver gd"; plain php bin/console cache:clear --env=dev; pics "$1, liip_imagine_driver: gd"
  E=("${X[@]}" HOME="$HOME" PATH="$PATH" LANG=C.UTF-8); }
echo "#### way 1: no ImageMagick, switched off in the configuration"; stop off; cd off || exit 1
sed -i '/^ *imagemagick:/,/path:/{s/enabled: true/enabled: false/;/path:/d}' app/config/ezplatform.yml; grep -n -A7 '^ *imagemagick:' app/config/ezplatform.yml
plain composer install; must "off: composer install goes on"; use off; cd ..
echo "#### way 2: ImageMagick installed after the stop"; stop inst; (sudo apt-get update && sudo apt-get install -y imagemagick) > "$O/apt" 2>&1 || no apt; ls -l /usr/bin/convert; convert -version | head -1
cd inst || exit 1; plain composer install; must "inst: composer install goes on"; use inst; cd ..
echo "#### with ImageMagick from the start"; new full; must "full: composer create-project"; cd full && use full; cd "$HOME/m"
echo "#### without the two variables, composer.json builds the theme with yarn build:prod"; X=(); E=(HOME="$HOME" PATH="$PATH" LANG=C.UTF-8)
python3 -I - "$GITHUB_WORKSPACE/src/composer.json" <<'P'
import sys
s=open(sys.argv[1]).read(); a='"EzSystems\\\\EzPlatformEncoreBundle\\\\Composer\\\\ScriptHandler::compileAssets"'; assert s.count(a)==1,s.count(a); open(sys.argv[1],'w').write(s.replace(a,'"yarn build:prod"'))
P
new yarn; must "yarn: composer create-project without the two variables"; find yarn/web/assets -name 'manifest.json' -o -name entrypoints.json | head; find full/web/assets -name 'manifest.json' -o -name entrypoints.json | head
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
