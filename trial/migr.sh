#!/usr/bin/env bash
# migr.sh <legacy|nexus> <as-is|registered>: an installed project with data, then only se7enxweb/doctrine-migrations is updated
set -u; T=$1 MODE=$2; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
short(){ grep -vE '^ *$' "$1" | head -"${2:-12}" | cut -c1-300; }
I=ibexa:doctrine:migrations P=doctrine:migrations; con(){ php bin/console "$@" -n --no-ansi; }
list(){ con "$1:list" > "$O/raw" 2>&1 || con "$1:versions" > "$O/raw" 2>&1; php -r 'preg_match_all("/([\\w\\\\]+)\\s*\\|\\s*(migrated|not migrated)[^|]*\\|\\s*([^|]*?)\\s*\\|/", file_get_contents($argv[1]), $m, PREG_SET_ORDER); foreach ($m as $x) echo "$x[1] | $x[2] | $x[3]\n";' "$O/raw"; }
platform(){ [ "$HAS" = yes ]; }
snap(){ php "$H/db.php" tables > "$O/$1.tables"; php "$H/db.php" records > "$O/$1.records"; list $P > "$O/$1.project"; con $P:status > "$O/$1.pstatus" 2>&1; if platform; then list $I > "$O/$1.platform"; con $I:status > "$O/$1.istatus" 2>&1; c=0; con $I:up-to-date > "$O/$1.utd" 2>&1 || c=$?; echo "$c" > "$O/$1.code"; fi; }
show(){ echo "-- $1: $(wc -l < "$O/$1.tables") tables, $(awk '{s+=$2} END {print s}' "$O/$1.tables") rows; records:"; sed 's/^/     /' "$O/$1.records"; echo "   project:"; sed 's/^/     /' "$O/$1.project"; if platform; then echo "   platform (up-to-date exit $(cat "$O/$1.code")):"; sed 's/^/     /' "$O/$1.platform"; fi; }

if case $MODE in registered*) true;; *) false;; esac && ! grep -q IbexaDoctrineMigrationsBundle config/bundles.php; then sed -i "s#^\( *\)Doctrine.Bundle.MigrationsBundle.DoctrineMigrationsBundle::class => .*#&\n\1Ibexa\\\\Bundle\\\\DoctrineMigrations\\\\IbexaDoctrineMigrationsBundle::class => ['all' => true],#" config/bundles.php; grep -n MigrationsBundle config/bundles.php; fi
HAS=no; grep -q IbexaDoctrineMigrationsBundle config/bundles.php && HAS=yes
echo "platform migrations registered: $HAS"
if [ "$T" = nexus ]; then php bin/install-legacy-links > "$O/x" 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > "$O/x" 2>&1; c=0; con exponential:install exponential-media > "$O/inst" 2>&1 || c=$?
else c=0; con exponential:install exponential-oss > "$O/inst" 2>&1 || c=$?; fi
echo "exponential:install exit $c"; [ $c = 0 ] || { tail -25 "$O/inst" | cut -c1-300; exit 1; }
php tests/DualKernel/symfony_content.php write dk-before "Written before the update" || no "content before the update"
composer show se7enxweb/doctrine-migrations | grep ^versions

mkdir -p migrations
pm(){ cat > "migrations/Version$1.php" <<Y
<?php
namespace DoctrineMigrations;
use Doctrine\DBAL\Schema\Schema;
final class Version$1 extends \Doctrine\Migrations\AbstractMigration
{
    public function up(Schema \$schema): void
    {
        \$this->addSql('CREATE TABLE $2 (id INTEGER NOT NULL, PRIMARY KEY (id))');
        \$this->addSql('INSERT INTO $2 (id) VALUES (1)');
    }
}
Y
}
pm 20260101000000 project_one
echo "=== with the old version, as installed"; snap inst; show inst
OPEN=no; case $MODE in *open) OPEN=yes;; esac
if platform && [ $OPEN = no ]; then
  c=0; con $I:migrate > "$O/m" 2>&1 || c=$?; echo "old version, $I:migrate exit $c"; [ $c = 0 ] || short "$O/m" 20
  if [ $c != 0 ]; then c=0; con $I:version --add --all > "$O/m" 2>&1 || c=$?; echo "old version, $I:version --add --all exit $c"; short "$O/m" 6; fi
fi
c=0; con $P:migrate > "$O/m" 2>&1 || c=$?; echo "old version, $P:migrate exit $c"; [ $c = 0 ] || short "$O/m" 20
[ $OPEN = yes ] && echo "=== with the old version, the platform migrations stay open" || echo "=== with the old version, everything has run"; snap before; show before
grep -q 'Version20260101000000 | migrated' "$O/before.project" || no "the migration of the project ran before the update"
! platform || [ $OPEN = yes ] || { [ -s "$O/before.platform" ] && ! grep -q 'not migrated' "$O/before.platform" && ok "before the update all platform migrations are recorded" || no "before the update platform migrations are open"; }
git status --porcelain --untracked-files=all | sort > "$O/git.before"

echo "=== composer update se7enxweb/doctrine-migrations"
c=0; composer update se7enxweb/doctrine-migrations --no-progress --no-ansi > "$O/u" 2>&1 || c=$?; echo "exit $c"; grep -E '^  - |Configuring|Unconfiguring|advisor|\[OK\]|\[KO\]|Error|Script' "$O/u" | cut -c1-200; [ $c = 0 ] && ok "composer update" || { no "composer update"; tail -30 "$O/u" | cut -c1-300; }
git status --porcelain --untracked-files=all | sort | comm -13 "$O/git.before" - | sed 's/^/   changed: /'
cmp composer.lock "$LOCK" && ok "the lock file is the one of the pull request" || no "the lock file differs"
composer show se7enxweb/doctrine-migrations | grep ^versions
for e in prod dev; do c=0; APP_ENV=$e APP_DEBUG=0 con cache:clear > "$O/cc" 2>&1 || c=$?; echo "cache:clear in $e exit $c"; [ $c = 0 ] || { no "cache:clear $e"; short "$O/cc"; }; done

echo "=== after the update, nothing run yet"; snap after; show after
cmp -s "$O/before.tables" "$O/after.tables" && ok "no table and no row has changed" || { no "tables changed"; diff "$O/before.tables" "$O/after.tables" | head; }
cmp -s "$O/before.records" "$O/after.records" && ok "the records are the same" || { no "records changed"; diff "$O/before.records" "$O/after.records"; }
cmp -s "$O/before.project" "$O/after.project" && ok "the status of the project's migrations is the same" || { no "project status"; diff "$O/before.project" "$O/after.project"; }
if platform; then
  cmp -s "$O/before.platform" "$O/after.platform" && echo "the order of the list is the same" || echo "the order of the list differs (see the two lists)"
  diff <(sort "$O/before.platform") <(sort "$O/after.platform") > "$O/d" && ok "the status of every platform migration is the same, with its date" || { no "platform status"; cat "$O/d"; }
  if [ $OPEN = yes ]; then
    [ "$(cat "$O/before.code")$(cat "$O/after.code")" = 11 ] && ok "up-to-date says the same as before, exit 1" || no "up-to-date"
    c=0; con $I:migrate > "$O/m" 2>&1 || c=$?; echo "the new version runs the open ones: exit $c"; grep -vE '^ *$' "$O/m" | tail -4 | cut -c1-200; [ $c = 0 ] && ok "the new version runs the open migrations" || { no "open migrations"; short "$O/m" 30; }
    snap opened; diff "$O/before.tables" "$O/opened.tables" && ok "on this installed database they change no table and no row" || no "the open migrations changed tables, see above"
    cmp -s "$O/before.project" "$O/opened.project" && ok "the project's own record is untouched" || no "project record"
    for x in tables records project platform pstatus; do cat "$O/opened.$x" > "$O/before.$x"; done; cat "$O/opened.code" > "$O/after.code"; fi
  [ "$(cat "$O/after.code")" = 0 ] && ok "up-to-date: nothing is open" || { no "up-to-date"; short "$O/after.utd"; }
  c=0; con $I:migrate > "$O/m" 2>&1 || c=$?; short "$O/m" 4; grep -q 'Already at the latest' "$O/m" && [ $c = 0 ] && ok "migrate without a new migration runs nothing" || no "migrate with nothing to do, exit $c"
  snap idle; cmp -s "$O/before.tables" "$O/idle.tables" && ok "after it still no table has changed" || { no "idle tables"; diff "$O/before.tables" "$O/idle.tables" | head; }
  echo "-- records after it:"; sed 's/^/     /' "$O/idle.records"
  cut -d'|' -f2- "$O/before.records" | sort > "$O/a"; cut -d'|' -f2- "$O/idle.records" | grep -v empty | sort > "$O/b"; diff "$O/a" "$O/b" && ok "every record is kept with its date and duration" || no "records lost or changed"

  echo "=== one new platform migration"; mkdir -p src/PlatformMigration; cp "$H/CreateTrialNotes.php" src/PlatformMigration/
  SV=config/services.yaml; [ -f config/app/services.yaml ] && SV=config/app/services.yaml
  printf "\n    App\\\\PlatformMigration\\\\CreateTrialNotes:\n        tags: ['ibexa.doctrine_migrations.migration']\n" >> "$SV"
  con cache:clear > "$O/cc" 2>&1 || { no "cache:clear with the new migration"; short "$O/cc"; }
  snap new; n=$(grep -c 'not migrated' "$O/new.platform"); [ "$n" = 1 ] && grep -q 'CreateTrialNotes | not migrated' "$O/new.platform" && ok "only the new migration is open" || { no "open: $n"; cat "$O/new.platform"; }
  c=0; con $I:migrate > "$O/m" 2>&1 || c=$?; short "$O/m" 8; [ $c = 0 ] || no "migrate exit $c"
  snap ran; diff "$O/before.tables" "$O/ran.tables" > "$O/d"; cat "$O/d"; [ "$(grep -c '^[<>]' "$O/d")" = 1 ] && grep -q '^> trial_note 1 ' "$O/d" && ok "the new migration ran, every other table is unchanged" || no "tables after the new migration"
  grep -q 'not migrated' "$O/ran.platform" && no "something is still open" || ok "nothing is open afterwards"
fi
echo "=== one new migration of the project"; snap base; pm 20270102000000 project_two
c=0; con $P:migrate > "$O/m" 2>&1 || c=$?; short "$O/m" 8; snap end; diff "$O/base.tables" "$O/end.tables" > "$O/d"; cat "$O/d"
[ $c = 0 ] && [ "$(grep -c '^[<>]' "$O/d")" = 1 ] && grep -q '^> project_two 1 ' "$O/d" && ok "the new migration of the project ran, and only that" || no "project migration, exit $c"
php tests/DualKernel/symfony_content.php read dk-before "Written before the update" && ok "content from before the update is read" || no "content after the update"
show end; echo "-- status of the project before and at the end"; diff "$O/before.pstatus" "$O/end.pstatus"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
