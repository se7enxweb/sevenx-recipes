#!/usr/bin/env bash
# c46.sh: two changes of core 4.6 in a new Nexus 1.2 project, in dev: memory of the reindex, and doctrine:database:drop
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0; U='mysql://root:root@127.0.0.1:3306/exponential'
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
one(){ c=0; /usr/bin/time -f 'peak %M KB' "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "== ${*:1:5}: exit $c, $(grep -E '^peak' "$O/x")"; }
must(){ one "$@"; [ $c = 0 ] || { no "$*"; tail -30 "$O/x" | cut -c1-300; }; }
sudo apt-get install -y time > /dev/null 2>&1; php -v | head -1; php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'
cd "$HOME/plain"; N=exponential-platform-nexus
must composer create-project "se7enxweb/$N:dev-x" p --no-interaction --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src12\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"dev-x\"}}}"; cd p || exit 1
V=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+')
echo "DATABASE_URL=\"$U?serverVersion=mariadb-$V&charset=utf8mb4\"" >> .env.local; grep -hE '^APP_ENV' .env .env.local
must php bin/console exponential:install exponential-media --no-interaction
R="php bin/console exponential:reindex --processes=1"
echo "#### before"; must $R; php "$H/index.php" "$U" list > "$O/before.list"; must $R --no-debug; php "$H/index.php" "$U" list > "$O/nodebug.list"
C=$(composer show se7enxweb/exponential-platform-dxp-core --path | awk '{print $2}'); (cd "$C" && mkdir -p tests && patch -p1 -N < "$H/core-4.6.diff" | grep -vE 'tests/'; for f in src/bundle/Core/Command/ReindexCommand.php src/bundle/Core/EventListener/SharedDatabaseCommandListener.php; do php -l $f; done; grep -n queryCollector src/bundle/Core/Resources/config/commands.yml) || no patch
must php bin/console cache:clear
echo "#### after"; must $R; php "$H/index.php" "$U" list > "$O/after.list"; must $R --no-debug; php "$H/index.php" "$U" list > "$O/after-nodebug.list"
wc -l "$O"/*.list; for l in nodebug after after-nodebug; do cmp "$O/before.list" "$O/$l.list" && ok "index $l" || no "index $l"; done
must php bin/console cache:clear --env=prod; APP_ENV=prod APP_DEBUG=0 must $R
echo "#### doctrine:database:drop, a database of the platform alone"
one php bin/console doctrine:database:drop; tail -4 "$O/x"; grep -q 'was not run' "$O/x" && no "refused"
docker exec db mariadb -h127.0.0.1 -uroot -proot exponential -e 'CREATE TABLE before_x LIKE ezsite_data; INSERT INTO before_x SELECT * FROM ezsite_data; SELECT * FROM ezsite_data'
docker exec db mariadb -h127.0.0.1 -uroot -proot exponential -e "DELETE FROM ezsite_data; INSERT INTO ezsite_data (name, value) VALUES ('ezpublish-version', '6.0.14')"
echo "-- with the version of Exponential in it"; one php bin/console doctrine:database:drop --force; tail -12 "$O/x"; [ $c = 113 ] && grep -q 'was not run' "$O/x" && ok refused || no "not refused"
docker exec db mariadb -h127.0.0.1 -uroot -proot exponential -e "SELECT COUNT(*) FROM ezcontentobject; DELETE FROM ezsite_data; INSERT INTO ezsite_data SELECT * FROM before_x"
echo "-- and without it again"; must php bin/console doctrine:database:drop --force; tail -3 "$O/x"
echo "-- a database that is not there"; must php bin/console doctrine:database:drop --force --if-exists; tail -3 "$O/x"
docker stop db > /dev/null; echo "-- a server that does not answer"; one php bin/console doctrine:database:drop --force; tail -12 "$O/x"; [ $c = 113 ] && ok refused || no "silent server"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
