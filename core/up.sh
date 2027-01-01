#!/usr/bin/env bash
# up.sh <version> <core> <type>: what the command of the release note does to a role whose state/assign policy is limited to a part of the tree
set -u; V=$1 N=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; C=se7enxweb/exponential-platform-dxp-core
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-25}" | cut -c1-230 | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x"; }; }
run composer create-project se7enxweb/exponential-platform-legacy:$V p --no-progress --no-ansi; must create-project; cd p || exit 1
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
[ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; }
mkdir -p public/build; for m in public/build public/assets/build public/assets/app/build; do [ -e $m/manifest.json ] || { mkdir -p $m; echo "{}" > $m/manifest.json; }; done
run php bin/console exponential:install $W -n; must "database installed"
composer config repositories.core "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/core\",\"options\":{\"symlink\":false,\"versions\":{\"$C\":\"$N\"}}}"
run composer update $C se7enxweb/tagsbundle --with-dependencies --no-progress --no-ansi; must "composer update"; composer show $C | sed -n 's/^versions/   core/p'
run php bin/console cache:clear; must cache:clear
pool(){ php bin/console cache:pool:clear cache.tagaware.filesystem > "$O/p" 2>&1 || php bin/console cache:clear > "$O/p" 2>&1 || no "the cache pool was not cleared"; }
dump(){ python3 -I "$H/dump.py" var/data.db > "$O/$1"; echo "   $1: $(grep -c '^table' "$O/$1") tables, $(grep -c '^table ez' "$O/$1") of them ez*, $(grep -c '^table ibexa_' "$O/$1") ibexa_*"; }
look(){ echo "-- $1"; php "$H/role.php" look "$O/s" legacy 2>&1 | grep -v '^{"message"' | cut -c1-250 | tee "$O/look"; grep -q 'content outside' "$O/look" || no "the look failed"; }
run php "$H/role.php" setup "$O/s"; must "roles and users"; pool; look "before the migrations"
\cp var/data.db "$O/before.db"
dump start; grep "^table ez" "$O/start" | head -80 | tr "\n" ";"; echo
run php bin/console exponential:database:adopt --no-ansi; q "$O/x"
run php bin/console ibexa:doctrine:migrations:versions --no-ansi; grep -iE 'assign|policies' "$O/x" | cut -c1-230
run php bin/console ibexa:doctrine:migrations:migrate --dry-run -n --no-ansi; q "$O/x"
S="SELECT DISTINCT r.name FROM ezrole r JOIN ezpolicy p ON p.role_id = r.id JOIN ezpolicy_limitation l ON l.policy_id = p.id WHERE p.module_name = 'state' AND p.function_name = 'assign' AND l.identifier IN ('Node', 'Subtree')"
run php bin/console doctrine:query:sql "$S"; q "$O/x"; run php bin/console dbal:run-sql "$S"; q "$O/x"
M='Ibexa\Bundle\RepositoryInstaller\Migration\RemoveStateAssignLocationLimitationsMigration'
dump after-dry-run; diff "$O/start" "$O/after-dry-run" | head -20
echo "#### A: the command of the note"; run php bin/console ibexa:doctrine:migrations:migrate -n -vv --no-ansi; grep -vE '^ *[{]"message"|^ *$' "$O/x" | cut -c1-170 | awk '/igrating|warning|Migration|notice/||n<4{print;n=(/Migration|igrating/)?0:n+1}' | head -130; must migrate; grep -o '"message":"These roles.*' "$O/x" | head -2 | cut -c1-400; dump after; diff "$O/start" "$O/after" | cut -c1-200 | head -60; look "after the migrations, no cache cleared"
pool;  look "after the migrations, cache pool cleared"
echo "#### B: the same database again, this migration recorded without being run"; \cp -f "$O/before.db" var/data.db; pool
run php bin/console exponential:database:adopt --apply --backup-exists -n --no-ansi; q "$O/x" 40
run php bin/console ibexa:doctrine:migrations:version "$M" --add -n --no-ansi; q "$O/x"; run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; q "$O/x" 8; must "migrate after recording"; pool; look "recorded, then migrated"
run php bin/console ibexa:doctrine:migrations:status --no-ansi; grep -E ' New |Executed ' "$O/x"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
