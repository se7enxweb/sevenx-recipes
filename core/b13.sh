#!/usr/bin/env bash
# b13.sh <database>: a released Nexus 1.3 website on core 5.1.7, with the bundle that brings ibexa:doctrine:migrations:*
set -u; DB=$1; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; C=se7enxweb/exponential-platform-dxp-core
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-25}" | cut -c1-220 | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x" 40; }; }
case $DB in mysql) U='mysql://root:root@127.0.0.1:3306/exponential?serverVersion=8.4.0&charset=utf8mb4';; postgresql) U='postgresql://exponential:exponential@127.0.0.1:5432/exponential?serverVersion=16&charset=utf8';; *) U='sqlite:///%kernel.project_dir%/var/data.db';; esac
run composer create-project se7enxweb/exponential-platform-nexus:1.3.0.21 p --no-progress --no-ansi; must create-project; cd p || exit 1
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$U\""; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
for m in public/build public/assets/build public/assets/app/build; do [ -e $m/manifest.json ] || { mkdir -p $m; echo "{}" > $m/manifest.json; }; done
run php bin/console exponential:install exponential-media -n; must "database installed by 1.3.0.21"
cp config/bundles.php "$O/bundles.before"
run composer update se7enxweb/ibexa-site-api se7enxweb/legacy-bridge $C se7enxweb/tagsbundle se7enxweb/site-bundle lcobucci/jwt --with-dependencies --no-progress --no-ansi; must "composer update"; grep -E '^  - (Upgr|Down|Inst|Remov)' "$O/x" | sort -u | cut -c1-140; for p in $C se7enxweb/legacy-bridge se7enxweb/ibexa-site-api lcobucci/jwt; do echo "   $p $(composer show $p | sed -n 's/^versions//p')"; done; diff "$O/bundles.before" config/bundles.php && echo "   config/bundles.php is unchanged"
run php bin/console cache:clear; must cache:clear
dump(){ php "$H/dump.php" "$U" > "$O/$1"; echo "   $1: $(wc -l < "$O/$1") tables"; }; project(){ for x in "doctrine:migrations:status" "doctrine:migrations:list" "kaliop:migration:status"; do echo "# $x"; php bin/console $x -n --no-ansi 2>&1 | grep -v '^ *{"message"'; echo "exit ${PIPESTATUS[0]}"; done > "$O/$1"; grep '^exit' "$O/$1" | tr '\n' ' '; echo; }
project lists-before; dump start; run php bin/console ibexa:doctrine:migrations:status; q "$O/x" 3
python3 -I - <<'P'
s=open('config/bundles.php').read(); k="    Ibexa\\Bundle\\RepositoryInstaller\\IbexaRepositoryInstallerBundle::class"; assert s.count(k)==1
open('config/bundles.php','w').write(s.replace(k,"    Ibexa\\Bundle\\DoctrineMigrations\\IbexaDoctrineMigrationsBundle::class => ['all' => true],\n"+k))
P
run php bin/console cache:clear; must "cache:clear with the line"; project lists-after; diff "$O/lists-before" "$O/lists-after" && ok "the commands of the project and of Kaliop list the same" || no "other lists"
run php bin/console ibexa:doctrine:migrations:versions --no-ansi; q "$O/x" 30
run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; must "ibexa:doctrine:migrations:migrate"; q "$O/x" 30; dump migrated; diff "$O/start" "$O/migrated" | cut -c1-300 | head -30
run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi --allow-no-migration; must "a second migrate"; q "$O/x" 4; dump again; diff "$O/migrated" "$O/again" && ok "the second run changes nothing" || no "the second run changes something"
run php bin/console ibexa:doctrine:migrations:status --no-ansi; grep -E ' New |Executed |Available ' "$O/x"
php -S 127.0.0.1:8200 -t public public/index.php > "$O/srv" 2>&1 & sleep 3; for p in / /adminui/login; do k=$(curl -s -L -o "$O/pg" -w '%{http_code}' http://127.0.0.1:8200$p); echo "   $p $k $(wc -c < "$O/pg")"; [ $k = 200 ] || { no "$p"; grep -hE 'CRITICAL' var/log/prod.log | tail -2 | cut -c1-300; }; done; kill %1
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
