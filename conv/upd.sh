#!/usr/bin/env bash
# upd.sh <legacy|nexus> <version> <package> <wanted version>: an existing project takes the new converter with the command of its notes; then texts are converted
set -uo pipefail; K=$1 V=$2 P=se7enxweb/$3 N=$4; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
ver(){ composer show "$P" --no-ansi 2>/dev/null | sed -n 's/^versions *: \* *//p'; }; short(){ grep -vE '^ *$|Deprecat' "$1" | tail -"$2" | cut -c1-260; }
s=; [ "$K" = nexus ] && s=--no-scripts
composer create-project "se7enxweb/exponential-platform-$K:$V" p --no-progress --no-ansi $s > "$O/c" 2>&1 && ok "create-project $K $V" || { no create-project; short "$O/c" 20; exit 1; }; cd p
if [ "$K" = legacy ] || grep -q 'symfony/dotenv\|symfony/flex' composer.json; then { echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0; fi
base=0; if [ "$K" = legacy ]; then [ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; }
 php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 && ok database || { no database; short "$O/x" 8; exit 1; }
 php bin/console debug:config framework assets 2>/dev/null | grep -oE "/[^' ]+manifest[^' ]*\.json" | sort -u | while read -r m; do [ -f "$m" ] || { mkdir -p "$(dirname "$m")"; echo '{}' > "$m"; }; done
else composer run-script post-update-cmd --no-ansi > "$O/b" 2>&1 || { base=$?; echo "  the project's own scripts stop already before the update, exit $base:"; short "$O/b" 4; }; fi
cat composer.json > "$O/j0"; echo "  before: $(ver) | asked for by: $(composer why "$P" --no-ansi 2>/dev/null | tr -s ' ' | tr '\n' ';' | cut -c1-300)"
echo "== composer update $P"; composer update "$P" --no-ansi > "$O/u" 2>&1; e=$?; echo "  exit $e"; grep -E 'Lock file operations|Package operations|  - (Upgrading|Downgrading|Installing|Removing|Locking)|Nothing to|Your requirements|Problem |advisor' "$O/u" | cut -c1-220 | head -40
if [ $e = 0 ]; then ok "composer update: exit 0"; elif [ $base != 0 ]; then echo "  composer update ends with the error of the project's own scripts"; else no "composer update: exit $e"; short "$O/u" 15; fi
v=$(ver); echo "  after: $v"; if [ "$v" = "$N" ]; then ok "the command of the notes brings $N"; else no "the command of the notes leaves $v, not $N"
 q=${N#v}; echo "== other form: composer require $P:^$q"; composer require "$P:^$q" --no-ansi > "$O/r" 2>&1; e=$?; echo "  exit $e"; grep -E 'Lock file operations|  - (Upgrading|Downgrading|Installing|Removing)|Your requirements|Problem |  - ' "$O/r" | cut -c1-240 | head -30; echo "  after: $(ver)"; [ "$(ver)" = "$N" ] && echo "  OTHER FORM brings $N" || { echo "  OTHER FORM does not bring $N"; short "$O/r" 12; }; fi
cmp -s composer.json "$O/j0" && echo "  composer.json unchanged" || echo "  composer.json changed"
echo "== php bin/console cache:clear"; php bin/console cache:clear > "$O/cc" 2>&1; e=$?; [ $e = 0 ] && ok cache:clear || { [ "$K" = nexus ] && { echo "  cache:clear: exit $e (project without a database)"; short "$O/cc" 4; } || { no "cache:clear: exit $e"; short "$O/cc" 8; }; }
[ "$(ver)" = "$N" ] || { echo "RESULT red"; exit 1; }
echo "== conversion with the installed package"; if [ "$K" = legacy ]; then export FROM_EXPONENTIAL="$O/legacy.json"; php "$H/final.php" samples "$FROM_EXPONENTIAL"; php "$H/final-store.php" create "$O/ids" > "$O/st" 2>&1; grep -q '^  stored: 14$' "$O/st" && ok "13 samples stored" || { no "samples stored"; short "$O/st" 5; }
 php bin/console ezxmltext:convert-to-richtext --no-progress --user admin -n > "$O/conv" 2>&1; e=$?; [ $e = 0 ] && ok "command: exit 0" || { no "command: exit $e"; short "$O/conv" 8; }; php "$H/final.php" check "$O/ids" | cut -c1-190; [ "${PIPESTATUS[0]}" = 0 ] && ok "13 samples keep their spaces" || no samples
else case $3 in ibexa-*) VC='Ibexa\FieldTypeRichText\RichText\Validator\Validator' SL=4;; *) VC='EzSystems\EzPlatformRichText\eZ\RichText\Validator\Validator' SL=2;; esac
 SP=$(find "$(pwd)/vendor" -path '*docbook/ezpublish.rng' | head -1); F=$(composer dump-autoload > /dev/null 2>&1; php -r 'require "vendor/autoload.php"; echo dirname((new ReflectionClass($argv[1]))->getFileName(), (int) $argv[2]);' "$VC" $SL); SP=$(cd "$F" && find . -path '*docbook/ezpublish.rng' | head -1 | sed 's/^\.//'); echo "  schema $SP"
 php "$H/samples.php" vendor/autoload.php "$VC" $SL "$SP" > "$O/sa" 2>&1; e=$?; cut -c1-220 "$O/sa" | tail -18; [ $e = 0 ] && ok "12 samples keep their spaces, export good" || no "samples"; fi
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
