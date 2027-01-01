#!/usr/bin/env bash
# trial/page.sh <template folder>: the template without the Composer plugin php-http/discovery: HTTP clients, container, console, pages
set -u; T=$1; W=$RUNNER_TEMP/w; mkdir -p $W/p; bad=0
fail(){ echo "::error::$1"; bad=1; }
x(){ "$@" > $W/x.log 2>&1; r=$?; echo "$*: exit $r"; [ $r = 0 ] || { tail -15 $W/x.log | cut -c1-300; fail "$1 $2"; }; }
git -C $T archive HEAD | tar xf - -C $W/p; cd $W/p
cat > $W/find.php <<'P'
<?php require 'vendor/autoload.php'; use Http\Discovery as D;
foreach ([D\Psr18ClientDiscovery::class => 'find', D\HttpClientDiscovery::class => 'find', D\HttpAsyncClientDiscovery::class => 'find', D\MessageFactoryDiscovery::class => 'find', D\UriFactoryDiscovery::class => 'find',
  D\Psr17FactoryDiscovery::class => ['findRequestFactory', 'findResponseFactory', 'findStreamFactory', 'findUriFactory', 'findServerRequestFactory']] as $c => $ms)
    foreach ((array) $ms as $m) { try { $r = get_class($c::$m()); } catch (Throwable $e) { $r = 'none: ' . get_class($e); } echo substr(strrchr($c, '\\'), 1), '::', $m, ' ', $r, "\n"; }
P
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } > .env.local
x composer install -n --no-progress --no-ansi --no-scripts; php $W/find.php > $W/with; grep -c '"php-http/discovery": true' composer.json; echo "== with the plugin"; cat $W/with
echo "packages that need php-http/discovery:"; composer why php-http/discovery -n --no-ansi | tr -s ' ' | cut -c1-120
mv vendor $W/vendor-with; sed -i 's#"php-http/discovery": true#"php-http/discovery": false#' composer.json; x composer install -n --no-progress --no-ansi; echo "== without the plugin"; php $W/find.php | tee $W/without; cmp $W/with $W/without && echo "same clients and factories" || fail "other clients"
git -C $T show HEAD:composer.json > $W/before.json; x php bin/console exponential:install exponential-media --no-interaction
corepack enable || true; x yarn install --non-interactive --network-timeout 600000; x yarn build:prod; x php bin/console assets:install --symlink --relative public; x composer ibexa-assets; x php bin/console lexik:jwt:generate-keypair; x php bin/console ibexa:graphql:generate-schema; x php bin/console cache:clear; x php bin/console list --raw; x php bin/console lint:container
pages(){ (exec php -S 127.0.0.1:8000 -t public $GITHUB_WORKSPACE/gh-workflows/actions/exponential-browser-tests/router.php > $W/web.log 2>&1) & w=$!; sleep 4
 for u in / /adminui/login; do h=$(curl -s -L -m 120 -o $W/page -w '%{http_code}' http://127.0.0.1:8000$u); echo "  $u: HTTP $h $(wc -c < $W/page) bytes $(grep -oE '<title>[^<]{0,80}' $W/page | head -1)"; [ "$h" = 200 ] || { head -c 400 $W/page; fail "$u answers $h"; }; done; kill $w; wait $w 2>/dev/null; }
pages; cat composer.json > $W/c1; composer update php-http/message php-http/discovery -n --no-progress --no-ansi > $W/u.log 2>&1; echo "update exit $?"; diff $W/c1 composer.json && echo "composer.json unchanged by an update" || fail "composer.json changed"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
