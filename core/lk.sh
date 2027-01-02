#!/usr/bin/env bash
# lk.sh <name>: a new lock (and vendor, where the repository has it) for one branch; the change is the artifact
set -u; N=$1 W=$GITHUB_WORKSPACE; O=$RUNNER_TEMP/o; mkdir -p "$O" "$W/out"; bad=0; cd "$W/repo"
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-30}" | cut -c1-220 | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x" 40; }; }
packs(){ grep -E '^  - (Upgr|Down|Inst|Remov|Lock)|advisor|onfiguring|ecipe' "$O/x" | grep -v Extracting | sort -u | cut -c1-170; }
C=se7enxweb/exponential-platform-dxp-core
case $N in
  starter-*) P="$C twig/twig lcobucci/jwt"; [ -d vendor ] || no "no vendor" ;;
  nexus-1.3) run composer install --no-progress --no-ansi --no-scripts; must install; run composer require 'se7enxweb/layouts-core:~2.0.3' --no-update --no-ansi; must require
    P="se7enxweb/layouts-core netgen/layouts-core se7enxweb/ibexa-site-api se7enxweb/site-bundle se7enxweb/sevenx_exponential_platform_v5_database_translator $C se7enxweb/tagsbundle twig/twig twig/intl-extra lcobucci/jwt" ;;
  nexus-1.3-bridge) run composer install --no-progress --no-ansi --no-scripts; must install; P="se7enxweb/legacy-bridge" ;;
  legacy-5.x) run composer install --no-progress --no-ansi --no-scripts; must install
    P="se7enxweb/legacy-bridge $C lcobucci/jwt se7enxweb/sevenx_exponential_platform_v5_database_translator se7enxweb/tagsbundle se7enxweb/site-bundle" ;;
  legacy-6.x|nexus-6.x) run composer install --no-progress --no-ansi --no-scripts; must install
    P="se7enxweb/legacy-bridge $C lcobucci/jwt se7enxweb/sevenx_exponential_platform_v5_database_translator se7enxweb/tagsbundle se7enxweb/site-bundle se7enxweb/ibexa-site-api se7enxweb/layouts-core se7enxweb/doctrine-migrations se7enxweb/fieldtype-richtext" ;;
  nexus-1.1.0.x|nexus-1.2.0.x) run composer install --no-progress --no-ansi --no-scripts; must install; git reset -q --hard; \cp "$W/trial/cl/$N/composer.json" composer.json
    P="se7enxweb/synergy se7enxweb/jwt"; [ $N = nexus-1.1.0.x ] && P="$P se7enxweb/twig se7enxweb/graphql-php" ;;
  nexus-1.2) run composer install --no-progress --no-ansi --no-scripts; must install
    P="$C se7enxweb/exponential-platform-dxp se7enxweb/tagsbundle se7enxweb/fieldtype-richtext se7enxweb/rest se7enxweb/core-persistence se7enxweb/i18n se7enxweb/richtext-datatype-bundle se7enxweb/jwt twig/twig twig/intl-extra" ;;
esac
git status --short -- . ':!vendor' | head
run composer update $P --minimal-changes --with-dependencies --no-scripts --no-progress --no-ansi; must "composer update"; packs
run composer validate --no-check-publish; must validate; run composer audit --locked --no-ansi; q "$O/x" 12
if [ -d var ] && [ -f var/data_dev.db ]; then
  echo "#### the demo database"; cp var/data_dev.db "$O/before.db"; export APP_ENV=dev
  run php bin/console cache:clear; must "cache:clear"
  run php bin/console ibexa:doctrine:migrations:status --no-ansi; q "$O/x" 30
  run php bin/console ibexa:doctrine:migrations:migrate -n --allow-no-migration --no-ansi; must "migrations of the platform"; q "$O/x" 12
  for d in before after; do [ $d = before ] && f="$O/before.db" || f=var/data_dev.db; sqlite3 "$f" .dump | sort > "$O/$d.sql"; done; echo "-- lines of the dump that changed"; diff "$O/before.sql" "$O/after.sql" | cut -c1-200 | head -60
fi
echo "#### files"; git add -A -- . > /dev/null 2>&1; git diff --cached --stat | tail -1; git diff --cached --name-only | awk -F/ '{print $1"/"$2"/"$3}' | sort | uniq -c | sort -rn | head -40
git diff --cached -- config symfony.lock composer.json .env | cut -c1-170 | head -120
git diff --cached --binary > "$W/out/$N.diff"; ls -l "$W/out"; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
