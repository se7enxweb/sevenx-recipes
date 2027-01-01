#!/usr/bin/env bash
# up.sh <database>: a released Nexus 1.2 website on the next core; one line in config/bundles.php, then only the migration for the bookmark key
set -u; DB=$1 V=v1.2.0.18 N=4.6.33.10; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; C=se7enxweb/exponential-platform-dxp-core
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-25}" | cut -c1-220 | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x"; }; }
url(){ case $DB in mysql) echo "mysql://root:root@127.0.0.1:3306/$1?serverVersion=8.4.0&charset=utf8mb4";; postgresql) echo "postgresql://exponential:exponential@127.0.0.1:5432/$1?serverVersion=16&charset=utf8";; *) echo "sqlite:///%kernel.project_dir%/var/data.db";; esac; }
U=$(url exponential); run composer create-project se7enxweb/exponential-platform-nexus:$V p --no-progress --no-ansi; must create-project; cd p || exit 1
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$U\""; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
[ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; }
mkdir -p public/build; for m in public/build public/assets/build public/assets/app/build; do [ -e $m/manifest.json ] || { mkdir -p $m; echo "{}" > $m/manifest.json; }; done
run php bin/console exponential:install exponential-media -n; must "database installed by $V"
composer config repositories.core "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/core\",\"options\":{\"symlink\":false,\"versions\":{\"$C\":\"$N\"}}}"
run composer update $C se7enxweb/tagsbundle --with-dependencies --no-progress --no-ansi; must "composer update"; composer show $C | sed -n 's/^versions/   core/p'; diff -rq "$GITHUB_WORKSPACE/core/src" vendor/$C/src && ok "the files under test are installed" || no "other files"
run php bin/console cache:clear; must cache:clear
bm(){ php "$H/bm.php" $1 "$U" 2>&1 | grep -v '^{"message"' | cut -c1-300; }; dump(){ php "$H/dump.php" "$U" > "$O/$1"; echo "   $1: $(wc -l < "$O/$1") tables"; }
project(){ for x in "doctrine:migrations:status" "doctrine:migrations:list" "kaliop:migration:status"; do echo "# $x"; php bin/console $x -n --no-ansi 2>&1 | grep -v '^ *{"message"'; echo "exit ${PIPESTATUS[0]}"; done > "$O/$1"; grep '^exit' "$O/$1" | tr '\n' ' '; echo; }
bm role; project lists-before; dump start
echo "#### without the line"; bm keys; bm zero; bm exponential; run php bin/console ibexa:doctrine:migrations:status; q "$O/x" 3; echo "   registered: $(grep -c IbexaDoctrineMigrationsBundle config/bundles.php)"
echo "#### with the line"; B='    Ibexa\Bundle\DoctrineMigrations\IbexaDoctrineMigrationsBundle::class => ["all" => true],'; python3 -I - "$B" <<'P'
import sys
s=open('config/bundles.php').read(); k="    Ibexa\\Bundle\\RepositoryInstaller\\IbexaRepositoryInstallerBundle::class"; assert s.count(k)==1
open('config/bundles.php','w').write(s.replace(k,sys.argv[1].replace('"',"'")+"\n"+k))
P
grep -n DoctrineMigrations config/bundles.php; run php bin/console cache:clear; must "cache:clear with the line"
project lists-after; diff "$O/lists-before" "$O/lists-after" && ok "the commands of the project and of Kaliop list the same" || no "other lists"
run php bin/console ibexa:doctrine:migrations:versions --no-ansi; q "$O/x" 20
run php bin/console exponential:database:adopt --apply --backup-exists -n --no-ansi; must "adopt --apply"; q "$O/x" 45; dump adopted; diff "$O/start" "$O/adopted" | head; bm keys
M='Ibexa\Bundle\RepositoryInstaller\Migration\DropBookmarkLocationForeignKeyMigration'
for i in 1 2; do run php bin/console ibexa:doctrine:migrations:execute --up "$M" -n --no-ansi; must "execute --up, run $i"; q "$O/x" 12; dump run$i; bm keys; bm limits; done
echo "-- adopted to run 1"; diff "$O/adopted" "$O/run1"; echo "-- run 1 to run 2"; diff "$O/run1" "$O/run2" && ok "the second run changes nothing" || echo "   the second run changes the lines above"
bm zero; bm exponential; run php bin/console ibexa:doctrine:migrations:status --no-ansi; grep -E ' New |Executed |Available ' "$O/x"
bm zero | grep -q ACCEPTED && ok "a bookmark without a location is possible" || no "still refused"; bm limits | grep -q '1 lim' && ok "the role kept its limitation" || no "role changed"
echo "#### a migration of the project itself"; mkdir -p migrations; printf '<?php\ndeclare(strict_types=1);\nnamespace DoctrineMigrations;\nuse Doctrine\\DBAL\\Schema\\Schema;\nuse Doctrine\\Migrations\\AbstractMigration;\nfinal class Version20270101000000 extends AbstractMigration\n{\n    public function up(Schema $schema): void\n    {\n        $this->addSql("CREATE TABLE trial_project (id INTEGER NOT NULL)");\n    }\n}\n' > migrations/Version20270101000000.php
run php bin/console doctrine:migrations:migrate -n --no-ansi; must "doctrine:migrations:migrate of the project"; q "$O/x" 6; dump project; diff "$O/run2" "$O/project"
run php bin/console kaliop:migration:migrate -n --no-ansi; must "kaliop:migration:migrate"; q "$O/x" 6
echo "#### new installations on the next core"; mv migrations/Version20270101000000.php "$O/"
inst(){ case $DB in sqlite) \mv -f var/data.db "$O/old-$1.db";; mysql) docker exec database mysql -h127.0.0.1 -uroot -proot -e "CREATE DATABASE $1 CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci" 2>/dev/null;; *) docker exec database psql -h127.0.0.1 -Uexponential -qc "CREATE DATABASE $1";; esac; U=$(url $1); export DATABASE_URL="$U"; run php bin/console cache:clear; run php bin/console exponential:install exponential-media -n; must "new installation, $1"; dump $1; bm keys; }
inst withline; \cp -f config/bundles.php "$O/b"; grep -v IbexaDoctrineMigrationsBundle "$O/b" > config/bundles.php; inst withoutline
for f in withline withoutline; do cut -d' ' -f1-5 "$O/$f" > "$O/$f.s"; done; diff "$O/withoutline.s" "$O/withline.s" && ok "the same tables, definitions and numbers of rows with and without the line" || echo "   the new installations differ, see above"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
