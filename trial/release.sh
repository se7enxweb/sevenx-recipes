#!/usr/bin/env bash
# trial/release.sh <package> <version>: a new project from Packagist, installed as the guide says, then composer update
set -u; P=$1; V=$2; W=$RUNNER_TEMP/w; mkdir -p $W; bad=0
fail(){ echo "::error::$1"; bad=1; }
x(){ "$@" > $W/x.log 2>&1; r=$?; echo "$*: exit $r"; [ $r = 0 ] || { tail -15 $W/x.log | cut -c1-300; fail "$1 $2"; }; }
for i in $(seq 60); do curl -fsS "https://repo.packagist.org/p2/$P.json" | grep -q "\"v$V\"" && break; sleep 20; done; echo "on Packagist after $i looks"
composer create-project $P:$V $W/p -n --no-progress --no-ansi > $W/c.log 2>&1; r=$?; echo "create-project exit $r; recipes configured: $(grep -c Configuring $W/c.log)"; grep -iE 'advisor|vulnerab|KO\]' $W/c.log | sort -u | head; [ $r = 0 ] || { tail -25 $W/c.log | cut -c1-300; exit 5; }
cd $W/p; php -v | head -1; composer show --locked 2>/dev/null | grep -E '^se7enxweb/(exponential-platform-dxp-core|user|synergy) ' | tr -s ' ' | cut -c1-90
grep -q "$V" $W/c.log && echo "installed $(grep -m1 -oE 'Installing se7enxweb/exponential-platform-nexus \([^)]*\)' $W/c.log)"
blocks(){ grep -nE '###[<>] se7enxweb/(exponential-platform-dxp|synergy) ###' .env; }
echo "blocks in .env: $(blocks | wc -l) lines"; sed -i 's/^HTTPCACHE_DEFAULT_TTL=.*/HTTPCACHE_DEFAULT_TTL=4321/' .env
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } > .env.local
x php bin/console exponential:install exponential-media --no-interaction
corepack enable || true; x yarn install --non-interactive --network-timeout 600000; x yarn build:prod; x php bin/console assets:install --symlink --relative public; x composer ibexa-assets
x php bin/console lexik:jwt:generate-keypair; x php bin/console ibexa:graphql:generate-schema; x php bin/console cache:clear
pages(){ (exec php -S 127.0.0.1:8000 -t public $GITHUB_WORKSPACE/gh-workflows/actions/exponential-browser-tests/router.php > $W/web.log 2>&1) & w=$!; sleep 4
 for u in / /adminui/login /legacy_admin/user/login; do h=$(curl -s -L -m 120 -o $W/page -w '%{http_code}' http://127.0.0.1:8000$u); echo "  $1 $u: HTTP $h $(wc -c < $W/page) bytes $(grep -oE '<title>[^<]{0,80}' $W/page | head -1)"; [ "$h" = 200 ] || { head -c 400 $W/page; fail "$1: $u answers $h"; }; done; kill $w; wait $w 2>/dev/null; }
pages new
snap(){ find . \( -path ./vendor -o -path ./var -o -path ./node_modules -o -path ./ezpublish_legacy -o -path ./public/bundles -o -path ./public/assets \) -prune -o -type f -print0 | sort -z | xargs -0 sha256sum > $W/$1; }
snap s1; echo "== composer update"; composer update -n --no-progress --no-ansi > $W/u.log 2>&1; r=$?; echo "exit $r; recipes configured: $(grep -c Configuring $W/u.log)"; [ $r = 0 ] || { tail -15 $W/u.log | cut -c1-300; fail "composer update"; }
grep -E '^ +- (Upgrading|Installing|Removing|Downgrading)' $W/u.log | grep -v Extracting | sort -u | cut -c1-140 | head -40; grep -E 'Configuring|\[KO\]' $W/u.log | sort -u | head -20; grep -iE 'advisor|vulnerab' $W/u.log | sort -u | head -5
snap s2; echo "files changed:"; diff $W/s1 $W/s2 | grep '^[<>]' | awk '{print "  "$1,$3}' | head -40
b=$(blocks | wc -l); echo "blocks in .env: $b lines"; [ $b = 0 ] || fail "a block in .env"; diff <(grep ' \./\.env$' $W/s1) <(grep ' \./\.env$' $W/s2) > /dev/null && echo ".env unchanged" || fail ".env changed"
x composer audit --locked --abandoned=ignore
pages updated
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
