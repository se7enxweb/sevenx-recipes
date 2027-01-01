#!/usr/bin/env bash
# role.sh role|ui|move <database> [line]: roles whose state/assign policy is limited to a part of the tree, with the changed migration
set -u; MODE=$1 DB=$2 LINE=${3:-}; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O/pic"; bad=0; C=se7enxweb/exponential-platform-dxp-core
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-25}" | cut -c1-${3:-230} | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x"; }; }
case $DB in mysql) U='mysql://root:root@127.0.0.1:3306/exponential?serverVersion=8.4.0&charset=utf8mb4';; postgresql) U='postgresql://exponential:exponential@127.0.0.1:5432/exponential?serverVersion=16&charset=utf8';; *) U='sqlite:///%kernel.project_dir%/var/data.db';; esac
project(){ # template version, folder, next core, folder of its source
  run composer create-project se7enxweb/exponential-platform-legacy:$1 $2 --no-progress --no-ansi; must "create-project $1"; cd $2 || exit 1
  { echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo "DATABASE_URL=\"$U\""; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
  [ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1; }; }
dummy(){ for m in public/build public/assets/build public/assets/app/build; do [ -e $m/manifest.json ] || { mkdir -p $m; echo "{}" > $m/manifest.json; }; done; }
core(){ composer config repositories.core "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/$2\",\"options\":{\"symlink\":false,\"versions\":{\"$C\":\"$1\"}}}"
  run composer update $C se7enxweb/tagsbundle --with-dependencies --no-progress --no-ansi; must "composer update"; composer show $C | sed -n 's/^versions/   core/p'; diff -rq "$GITHUB_WORKSPACE/$2/src" vendor/$C/src && ok "the files under test are installed" || no "other files"; run php bin/console cache:clear; must cache:clear; }
pool(){ php bin/console cache:pool:clear cache.tagaware.filesystem > "$O/p" 2>&1 || php bin/console cache:clear > "$O/p" 2>&1 || no "the cache pool was not cleared"; }
look(){ echo "-- $1"; php "$H/role.php" look "$O/s" legacy 2>&1 | grep -v '^{"message"' | cut -c1-210 | tee "$O/look-$2"; grep -q 'content outside' "$O/look-$2" || no "the look failed"; }
dump(){ php "$H/dump.php" "$U" > "$O/$1"; echo "   $1: $(wc -l < "$O/$1") tables"; }
warned(){ tr -s ' \n' ' ' < "$O/x" | grep -q 'limitation: Trial Node, Trial Subtree' && ok "$1 names both roles" || { no "$1 does not name the roles"; q "$O/x"; }; }
same(){ diff "$O/look-$1" "$O/look-$2" > "$O/d" && ok "the rights and the limitations are the same: $1, $2" || { no "other rights"; cat "$O/d"; }; }
if [ "$MODE" != move2 ]; then
  echo "php $(php -r 'echo PHP_VERSION;')"; project v4.6.23.18 p; [ $MODE = ui ] || dummy
  run php bin/console exponential:install exponential-oss -n; must "database installed"
  [ $MODE = ui ] && { dummy; }
  core 4.6.33.10 core46; run php "$H/role.php" setup "$O/s"; must "roles and users"; pool; look "4.6, before the migrations" start
fi
if [ $MODE = role ]; then
  dump before; run php bin/console exponential:database:adopt --no-ansi; warned "adopt without --apply"
  run php bin/console ibexa:doctrine:migrations:migrate --dry-run -n --no-ansi; warned "migrate --dry-run"; dump dry; diff "$O/before" "$O/dry" && ok "the dry run changed nothing" || no "the dry run changed something"
  run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; must migrate; warned migrate; q "$O/x" 12 420; dump after; diff "$O/before" "$O/after"; pool; look "after the migrations" after; same start after
  run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; must "migrate again"; q "$O/x" 5
fi
if [ $MODE = move ]; then # all migrations of 4.6 are recorded but this one, as after an older release that did not have it
  run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; must "migrate on 4.6"; warned "migrate on 4.6"
  run php bin/console ibexa:doctrine:migrations:version 'Ibexa\Bundle\RepositoryInstaller\Migration\RemoveStateAssignLocationLimitationsMigration' --delete -n --no-ansi; must "one migration is pending again"
fi
if [ $MODE = move2 ]; then
  echo "php $(php -r 'echo PHP_VERSION;')"; case $LINE in 5) project v5.0.3.17 q;; *) project v6.0.0.4 q;; esac; dummy; [ $DB = sqlite ] && { mkdir -p var; \cp -f ../p/var/data.db var/data.db; }
  case $LINE in 5) core 5.1.7 core5;; *) core 6.0.0.11 core6;; esac; dump moved; echo "   $(grep -c '^ez' "$O/moved") ez*, $(grep -c '^ibexa_' "$O/moved") ibexa_*"
  run php bin/console ibexa:doctrine:migrations:status --no-ansi; grep -E ' New |Executed |Available ' "$O/x"; run php bin/console ibexa:doctrine:migrations:migrate --dry-run -n --no-ansi; q "$O/x" 20 420
  run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; M=$c; q "$O/x" 30 420; if [ $M = 0 ]; then warned migrate; else echo "NOTE migrate ended with $M"; fi; dump done; echo "   $(grep -c '^ez' "$O/done") ez*, $(grep -c '^ibexa_' "$O/done") ibexa_*"
  pool; look "line $LINE, after migrate" moved; grep -vE 'Exponential|PHP Warn' "$O/look-start" > "$O/look-a"; grep -vE 'Exponential|PHP Warn' "$O/look-moved" > "$O/look-b"; same a b
fi
if [ $MODE = ui ]; then
  php bin/console assets:install --symlink --relative public > /dev/null 2>&1
  yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 && ok "yarn install" || { no "yarn install"; q "$O/x" 6; }
  for s in build:prod build; do grep -q "\"$s\"" package.json && { yarn $s > "$O/x" 2>&1 && ok "yarn $s" || { no "yarn $s"; q "$O/x" 12; }; break; }; done
  [ -e node_modules/.bin/ibexa-generate-tsconfig ] && yarn ibexa-generate-tsconfig --use-relative-paths > "$O/x" 2>&1
  yarn ibexa:build > "$O/x" 2>&1 && ok "yarn ibexa:build" || { no "yarn ibexa:build"; q "$O/x" 12; }
  run php bin/console cache:clear; must cache:clear
  run php bin/console ibexa:doctrine:migrations:migrate -n --no-ansi; must migrate; warned migrate; pool
  printf '<?php $f = __DIR__ . parse_url($_SERVER["REQUEST_URI"], PHP_URL_PATH); if (is_file($f)) { return false; } $_SERVER["SCRIPT_FILENAME"] = __DIR__ . "/index.php"; $_SERVER["SCRIPT_NAME"] = "/index.php"; require __DIR__ . "/index.php";' > public/trial-router.php
  PHP_CLI_SERVER_WORKERS=4 php -d memory_limit=-1 -S 127.0.0.1:8200 -t public public/trial-router.php > "$O/srv" 2>&1 & sleep 3
  ui(){ echo "-- browser: $1, $2"; NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/ui.js" http://127.0.0.1:8200 /admin "$1" "$2" "$O/pic" || no "browser: $1, $2"; php "$H/pol.php" "$U"; }
  php "$H/pol.php" "$U"; \cp -f var/data.db "$O/keep.db"
  ui Node look; ui Subtree look; ui Node save; pool; look "after the policy of the role Trial Node was opened and saved" saved
  echo "-- after the failed save: delete"; ui Node delete; echo "-- a policy without limitations is added, then delete again"; ui Node clear; ui Node delete
  \cp -f "$O/keep.db" var/data.db; pool; ui Node replace; ui Subtree replace; pool; look "after the policies were deleted and added again, limited to the section Standard" replaced
  run php bin/console exponential:database:adopt --no-ansi; tr -s ' \n' ' ' < "$O/x" | grep -q 'Location or Subtree limitation' && no "adopt still names a role" || ok "adopt names no role any more"
  grep -hE 'CRITICAL|\.ERROR' var/log/prod.log | cut -c1-300 | sed -E 's/^\[[^]]*\]//' | sort | uniq -c | sort -rn | head -6
fi
for t in ez ibexa_; do L=$(php "$H/dump.php" "$U" | grep -c "^${t}policy_limitation "); [ $L = 1 ] || continue
for x in "SELECT DISTINCT r.name FROM ${t}role r JOIN ${t}policy p ON p.role_id = r.id JOIN ${t}policy_limitation l ON l.policy_id = p.id WHERE p.module_name = 'state' AND p.function_name = 'assign' AND l.identifier IN ('Node', 'Subtree')" "SELECT DISTINCT r.name FROM ${t}role r JOIN ${t}policy p ON p.role_id = r.id LEFT JOIN ${t}policy_limitation l ON l.policy_id = p.id WHERE p.module_name = 'state' AND p.function_name = 'assign' AND l.id IS NULL"; do run php bin/console doctrine:query:sql "$x"; q "$O/x" 12; run php bin/console dbal:run-sql "$x"; q "$O/x" 12; done; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
