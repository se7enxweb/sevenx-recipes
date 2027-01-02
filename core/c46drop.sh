#!/usr/bin/env bash
# c46drop.sh alone|legacy mariadb|pgsql: doctrine:database:drop with the change of core 4.6, on real databases
set -u; T=$1 B=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
one(){ c=0; "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "== ${*:1:6}: exit $c"; }
must(){ one "$@"; [ $c = 0 ] || { no "$*"; tail -30 "$O/x" | cut -c1-300; }; }
say(){ sed -E '/^ *$/d' "$O/x" | tail -12 | cut -c1-250; }
php -v | head -1; cd "$HOME/plain"
if [ $T = alone ]; then N=exponential-platform-dxp-skeleton; must composer create-project "se7enxweb/$N:4.6.99" p --no-interaction --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/skel\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"4.6.99\"}}}"; I=exponential-oss
else must composer create-project se7enxweb/exponential-platform-legacy:v4.6.23.18 p --no-interaction; I=exponential-oss; fi; cd p || exit 1
if [ $B = mariadb ]; then
  V=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+'); U="mysql://root:root@127.0.0.1:3306/exponential?serverVersion=mariadb-$V&charset=utf8mb4"
  q(){ docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e "$1"; }; there(){ q "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='exponential'"; }; tables(){ q "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='exponential'"; }; rows(){ q "SELECT COUNT(*) FROM exponential.ezcontentobject"; }
else
  V=16; U="postgresql://postgres:root@127.0.0.1:5432/exponential?serverVersion=16&charset=utf8"
  q(){ docker exec db psql -U postgres -At -d "${2:-postgres}" -c "$1"; }; there(){ q "SELECT COUNT(*) FROM pg_database WHERE datname='exponential'"; }; tables(){ q "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='public'" exponential; }; rows(){ q "SELECT COUNT(*) FROM ezcontentobject" exponential; }
fi
echo "server $V"; echo "DATABASE_URL=\"$U\"" >> .env.local
must php bin/console exponential:install $I --no-interaction; composer show 2>/dev/null | grep -E "^se7enxweb/(exponential|legacy-bridge) " || echo "no Exponential in this project"; php bin/console dbal:run-sql "SELECT name, value FROM ezsite_data" 2>&1 | sed '/^ *$/d' | head -12
C=$(composer show se7enxweb/exponential-platform-dxp-core --path | awk '{print $2}'); (cd "$C" && mkdir -p tests && patch -p1 -N < "$H/core-4.6.diff" | grep -v tests/; php -l src/bundle/Core/EventListener/SharedDatabaseCommandListener.php) || no patch
must php bin/console cache:clear; t=$(tables) r=$(rows); echo "tables $t, content $r"
if [ $T = legacy ]; then
  echo "#### the database Exponential uses too"
  for a in "" "--force" "--force --if-exists" "--force --connection=default"; do one php bin/console doctrine:database:drop $a; say; [ $c = 113 ] && grep -q 'was not run' "$O/x" && ok "refused $a" || no "not refused $a"; done
  one php bin/console doctrine:database:drop --force --env=prod; [ $c = 113 ] && ok "refused in prod" || no "prod"
  [ "$(there)" = 1 ] && [ "$(tables)" = "$t" ] && [ "$(rows)" = "$r" ] && ok "still there: $(tables) tables, $(rows) content items" || no "the database has changed"
else
  echo "#### the database of the platform alone"
  one php bin/console doctrine:database:drop; say; [ $c = 2 ] && [ "$(there)" = 1 ] && ok "without --force only the message of the command" || no "without --force"
  must php bin/console doctrine:database:drop --force; say; [ "$(there)" = 0 ] && ok "removed" || no "still there"
  echo "#### the database is missing"
  one php bin/console doctrine:database:drop --force; say; grep -q 'was not run' "$O/x" && no "refused" || ok "the message of the command itself, exit $c"
  one php bin/console doctrine:database:drop --force --if-exists; say; [ $c = 0 ] && ok "--if-exists" || no "--if-exists"
  must php bin/console doctrine:database:create; say; one php bin/console doctrine:database:drop --force; say; [ $c = 0 ] && [ "$(there)" = 0 ] && ok "an empty database is removed" || no "empty database"
fi
docker stop db > /dev/null; echo "#### the server does not answer"; one php bin/console doctrine:database:drop --force; say; [ $c = 113 ] && ok refused || no "silent server"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
