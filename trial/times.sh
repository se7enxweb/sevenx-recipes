#!/usr/bin/env bash
# times.sh <dev|prod> <yes|no: with the custom tags bundle> <0|1: opcache>
set -u; E=$1 T=$2 C=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/pic"
for v in $(env | grep -oE '^(COMPOSER|APP|SYMFONY)_[A-Z_]*'); do unset $v; done; command -v yarn > /dev/null || npm install -g yarn > /dev/null 2>&1; php -v | head -1; nproc
composer create-project se7enxweb/exponential-platform-legacy:v6.0.0.4 p -n --no-progress --no-ansi > "$O/x" 2>&1 || { tail -20 "$O/x"; exit 1; }; cd p
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local; php bin/install-legacy-links > /dev/null 2>&1
php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 || { tail -20 "$O/x"; exit 1; }
[ $T = no ] && { sed -i '/CustomTagsBundle/d' config/bundles.php; for f in config/packages/exponential_platform_custom_tags.yaml; do [ -f $f ] && mv $f "$O/"; done; echo "without the custom tags: $(grep -c CustomTags config/bundles.php) lines left"; }
echo "APP_ENV=$E" >> .env.local; [ $E = prod ] && echo 'APP_DEBUG=0' >> .env.local
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 || tail -5 "$O/x"
php bin/console cache:clear > "$O/x" 2>&1 || { tail -20 "$O/x"; exit 1; }; composer ibexa-assets > "$O/x" 2>&1 || { tail -20 "$O/x"; exit 1; }
echo "== $E, custom tags $T, opcache $C"
SLOW_LOG="$O/slow" ENTRY=index.php PHP_CLI_SERVER_WORKERS=4 php -d opcache.enable_cli=$C -S 127.0.0.1:8300 -t public "$H/router.php" > "$O/srv" 2>&1 & s=$!; sleep 3; touch "$O/slow"
NODE_PATH=$RUNNER_TEMP/pw/node_modules "$NODE24" "$H/times.js" http://127.0.0.1:8300 "$O/pic"; c=$?; kill $s
echo "== what the server did for longer than 30 s"; head -150 "$O/slow" | cut -c1-180; grep -hE 'CRITICAL|EMERGENCY' var/log/*.log 2>/dev/null | cut -c1-300 | sort | uniq -c | tail -5; echo "RESULT $c"; exit $c
