#!/usr/bin/env bash
# only.sh: a project of v5.0.3.17, only Exponential updated, then content types made in Exponential and used in the platform
set -u; H=$(cd "$(dirname "$0")"; pwd); bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'
composer create-project se7enxweb/exponential-platform-legacy:v5.0.3.17 p > c.log 2>&1 && ok create || { tail -30 c.log; exit 1; }
cd p; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_dev.db"' >> .env.local; cp composer.lock ../before.lock
php bin/console exponential:install exponential-oss --no-interaction > ../i.log 2>&1 && ok install || { tail -30 ../i.log; exit 1; }
echo "== with 128M"; php -d memory_limit=128M "$(command -v composer)" update se7enxweb/exponential --dry-run > ../u128.log 2>&1 && echo "   enough" || { echo "   not enough"; grep -m1 -i 'memory' ../u128.log; }
echo "== with the php.ini"; composer update se7enxweb/exponential --profile > ../u.log 2>&1 && ok "composer update se7enxweb/exponential" || { tail -40 ../u.log; no update; }
grep -E 'Memory usage' ../u.log | sort -t: -k2 | tail -1; grep -E '^  - (Upg|Inst|Rem|Down)|advisor' ../u.log | sort -u
f=$(readlink -f ezpublish_legacy/kernel/classes/ezpersistentobject.php); composer show se7enxweb/exponential | grep -E '^(versions|source)'
php bin/console cache:clear > /dev/null 2>&1 && ok cache:clear || no cache:clear
mkdir -p tests/core; cp "$H"/{legacy_editing,legacy_classes,edit_content}.php tests/core/; export SQLITE_FILE=$PWD/var/data_dev.db
leg(){ php bin/console --siteaccess=legacy_admin ezpublish:legacy:script "../tests/core/$1.php" --run=main > ../o.txt 2>&1; grep -E '^(ok|FAILED|PASS|FAIL)|rror|ception' ../o.txt | cut -c1-400 | head -25; php bin/console cache:pool:clear --all > /dev/null 2>&1; grep -q '^PASS' ../o.txt; }
leg legacy_editing && ok "a new content type and content" || no "a new content type and content"
leg legacy_classes && ok "stored again, copied, removed" || no "stored again, copied, removed"
php tests/core/edit_content.php existing main 2>&1 | grep -E '^(ok|FAILED|PASS|FAIL|  )' | cut -c1-400 | tee ../p.txt; grep -q '^PASS' ../p.txt && ok "the platform reads them" || no "the platform reads them"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
