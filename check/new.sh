#!/usr/bin/env bash
# new.sh <version>: a new project with the commands of the README, default environment, SQLite
set -u; V=$1; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; cd "$HOME/plain" || exit 1; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
# a shell without the variables of the runner, and without a terminal
run(){ c=0; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 COREPACK_ENABLE_DOWNLOAD_PROMPT=0 "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "== $(echo "$*" | cut -c1-170): exit $c"
  [ $c = 0 ] || { no "$(echo "$*" | cut -c1-90)"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -v '^ *$' | tail -40 | cut -c1-300; }; }
php -v | head -1; php -r 'echo "memory_limit ",ini_get("memory_limit"),"\n";'; node -v
case $V in
  nexus-*) A=/adminui; D=nexus; I=exponential-media; r=${V#nexus-}; [ $r = 1.2.0.19 ] && r=v$r; run composer create-project se7enxweb/exponential-platform-nexus:$r nexus;;
  legacy-*) A=/admin; D=exponential_website; I=exponential-oss; run composer create-project 'se7enxweb/exponential-platform-legacy:~5.0.3.2' exponential_website;;
esac
grep -E '^Installing se7enxweb/exponential-platform|advisor|abandoned|Skipping "|[Ww]arning' "$O/x" | sort | uniq -c | head -20 | cut -c1-220
grep -qE "^Installing se7enxweb/exponential-platform-(nexus|legacy) \(v?${V#*-}\)" "$O/x" && ok "the version is ${V#*-}" || no "another version was installed"
cd $D || exit 1; cp .env .env.local
sed -i "s/^APP_SECRET=.*/APP_SECRET=$(openssl rand -hex 16)/" .env.local; grep -E '^APP_ENV' .env.local
case $V in nexus-1.2*) grep -qE '^DATABASE_URL="?sqlite' .env.local && echo "SQLite is the default" || { echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local; echo "DATABASE_URL set for SQLite, as step 3 says"; };;
  nexus-*) grep -qE '^DATABASE_URL="?sqlite' .env.local && echo "SQLite is the default" || { l=$(grep -E '^# DATABASE_URL="sqlite' .env | head -1 | cut -c3-); echo "$l" >> .env.local; echo "SQLite is not the default; the commented line of .env is used: $l"; };;
  legacy-*) printf 'DATABASE_URL="sqlite:///%%kernel.project_dir%%/var/data_%%kernel.environment%%.db"\nMESSENGER_TRANSPORT_DSN=sync://\n' >> .env.local;; esac
run php bin/console exponential:install $I --no-interaction; ls var/*.db
run yarn install
case $V in
  nexus-1.3*) run yarn build:dev; run php bin/console assets:install --symlink --relative public; run yarn ibexa:build;;
  nexus-1.2*) run yarn build:prod; run php bin/console assets:install --symlink --relative public; run composer ibexa-assets;;
  legacy-*) run yarn build; run php bin/console assets:install --symlink --relative public; run php bin/console ezpublish:legacy:assets_install --symlink --relative public
    run php bin/console ezpublish:legacybundles:install_extensions --relative; run php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php; run yarn ibexa:build;;
esac
run php bin/console lexik:jwt:generate-keypair
case $V in nexus-*) run php bin/console ibexa:graphql:generate-schema;; esac
run php bin/console cache:clear
env -i HOME="$HOME" PATH="$PATH" php -S 127.0.0.1:8080 -t public > "$O/server" 2>&1 & sleep 3
P="/ $A/ /legacy_admin/user/login"; case $V in nexus-1.2*) ;; *) P="$P /legacy_site/";; esac
for p in $P; do
  s=$(curl -s -L -o "$O/page" -w '%{http_code}' "http://127.0.0.1:8080$p"); t=$(grep -oE '<title>[^<]*' "$O/page" | head -1 | cut -c8-80)
  [ "$s" = 200 ] && ok "$p 200, $(stat -c %s "$O/page") bytes, title: $t" || no "$p $s, title: $t"
  grep -qE 'googletagmanager\.com|google-analytics\.com|(^|[^A-Za-z0-9])(G|GTM|UA|AW)-[A-Z0-9]{6,}' "$O/page" && no "$p names a script or an ID of Google" || ok "$p without script and ID of Google"
done
show(){ echo "---- $1: $(curl -s -L -o "$O/page" -w '%{http_code} %{size_download} %{url_effective}' http://127.0.0.1:8080/)"; python3 -I "$H/text.py" "$O/page"; }
show "start page as built by the README"; show "the same again"
case $V in nexus-1.2*) grep -nE "build_dev|output_path|builds" -r config/app/packages/webpack_encore.yaml config/app/server | head; ls public/assets/app 2>/dev/null; grep -hE 'CRITICAL|ERROR' var/log/dev.log | sort | uniq -c | sort -rn | head -5 | cut -c1-400; run yarn build:dev; run php bin/console cache:clear; show "start page after yarn build:dev";; esac
# what a browser loads; the files of the project itself must be there too
mkdir -p "$RUNNER_TEMP/pw"; (cd "$RUNNER_TEMP/pw" && npm init -y > /dev/null && npm install playwright > /dev/null 2>&1 && npx playwright install --with-deps chromium > /dev/null 2>&1) || echo "no browser"
NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/outside.js" http://127.0.0.1:8080 $P
echo "files that are missing:"; sed 's/\x1b\[[0-9;]*m//g' "$O/server" | grep -E '\[404\]' | sed -E 's/^.*\[404\]: //' | sort | uniq -c | head -10 | cut -c1-200
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
