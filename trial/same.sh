#!/usr/bin/env bash
# same.sh: the open platform migrations of one Nexus database, run once by the old and once by the new version
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; I=ibexa:doctrine:migrations; D=var/data_dev.db
con(){ php bin/console "$@" -n --no-ansi; }; group(){ php -r '$p=new PDO("sqlite:var/data_dev.db"); foreach($p->query("SELECT id, identifier FROM ibexa_object_state_group") as $r) echo "   state group $r[0]: $r[1]\n";'; }
sed -i "s#^\( *\)Doctrine.Bundle.MigrationsBundle.DoctrineMigrationsBundle::class => .*#&\n\1Ibexa\\\\Bundle\\\\DoctrineMigrations\\\\IbexaDoctrineMigrationsBundle::class => ['all' => true],#" config/bundles.php
php bin/install-legacy-links > /dev/null 2>&1; php bin/console ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1
con exponential:install exponential-media > "$O/x" 2>&1 || { no install; tail "$O/x"; exit 1; }
cat $D > "$O/start.db"; php "$H/db.php" tables > "$O/start"; echo "as installed:"; group
run(){ echo "== $1: $(composer show se7enxweb/doctrine-migrations | grep ^versions)"; cat "$O/start.db" > $D; c=0; con $I:migrate > "$O/m" 2>&1 || c=$?; echo "migrate exit $c"; grep finished "$O/m"; [ $c = 0 ] || no "$1 migrate"; php "$H/db.php" tables > "$O/$1"; echo "tables with other content than after the installation:"; diff "$O/start" "$O/$1" | grep '^>' ; group; }
run old; composer update se7enxweb/doctrine-migrations --no-progress --no-ansi > "$O/u" 2>&1 || no update; con cache:clear > /dev/null 2>&1; run new
cmp "$O/old" "$O/new" && ok "every table has the same content with both versions" || { no "different"; diff "$O/old" "$O/new"; }
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
