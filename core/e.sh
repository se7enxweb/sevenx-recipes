#!/usr/bin/env bash
# e.sh <before|after>: the test of embedded content with the lock of Legacy 5.x as it is, and with the newer packages
set -u; bad=0; C=$PWD/trial/core; composer config -g github-oauth.github.com "$GH"
[ $1 = before ] || \cp "$C/new.lock" src/composer.lock
repo="{\"type\":\"path\",\"url\":\"$PWD/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/exponential-platform-legacy\":\"5.x-dev\"}}}"
composer create-project se7enxweb/exponential-platform-legacy project 5.x-dev --repository="$repo" --no-progress > c.log 2>&1 || { tail -40 c.log; exit 1; }
cd project; \cp "$C/embedded_content.php" "$C/site_api_view.yaml" tests/DualKernel/
for p in ibexa-site-api site-legacy-bundle exponential-velocity eztags; do composer show se7enxweb/$p | grep ^versions | sed "s/^/$p /"; done
printf 'APP_ENV=dev\nSERVER_ENVIRONMENT=dev\nAPP_SECRET=%s\nDATABASE_URL="sqlite:///%%kernel.project_dir%%/var/data_%%kernel.environment%%.db"\nMESSENGER_TRANSPORT_DSN=sync://\nSEARCH_ENGINE=legacy\n' "$(openssl rand -hex 16)" > .env.local
{ php bin/console exponential:install --no-interaction exponential-oss && php bin/console assets:install --symlink --relative public && php bin/console ezpublish:legacybundles:install_extensions --relative && php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php && php bin/console cache:clear && yarn install --non-interactive && yarn build; } > ../i.log 2>&1 || { tail -40 ../i.log; exit 1; }
t(){ echo "== $*"; php tests/DualKernel/embedded_content.php "$@" 2> ../err | grep -E '^(PASS|FAIL)' | cut -c1-700; r=${PIPESTATUS[0]}; [ $r = 0 ] || { bad=1; tail -3 ../err; }; }
serve(){ php -S 127.0.0.1:$1 -t public > ../server-$1.log 2>&1 & sleep 3; }
set4(){ \cp tests/DualKernel/site_api_view.yaml config/packages/; php bin/console cache:clear > /dev/null 2>&1; }; unset4(){ mv config/packages/site_api_view.yaml ..; php bin/console cache:clear > /dev/null 2>&1; }
serve 8080; t write one; t check one http://127.0.0.1:8080; set4; t check one http://127.0.0.1:8080; unset4
printf 'APP_ENV=prod\nAPP_DEBUG=0\n' >> .env.local; cp var/data_dev.db var/data_prod.db; php bin/console cache:clear > /dev/null 2>&1
serve 8081; t check one http://127.0.0.1:8081; set4; t check one http://127.0.0.1:8081; unset4
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
