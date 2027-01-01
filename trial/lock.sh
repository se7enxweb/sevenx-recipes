#!/usr/bin/env bash
# lock.sh <legacy|nexus>: which name the lock group has, and what each kernel does with each of the two names
set -u; T=$1; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; export APP_ENV=dev; con(){ php bin/console "$@" -n --no-ansi; }; W=exponential-oss PA=/admin
name(){ php -r '$p=new PDO("sqlite:var/data_dev.db"); foreach($p->query("SELECT identifier FROM ibexa_object_state_group") as $r) echo $r[0]," ";'; }; setname(){ php -r '$p=new PDO("sqlite:var/data_dev.db"); $q=$p->prepare("UPDATE ibexa_object_state_group SET identifier=? WHERE identifier LIKE ?"); $q->execute([$argv[1],"%_lock"]);' "$1"; con cache:pool:clear --all > /dev/null 2>&1; }
leg(){ php bin/console --siteaccess=legacy_admin ezpublish:legacy:script ../trial/legacy.php "--do=$1" "--id=$2" 2>&1 | grep -vE '^ *$' | cut -c1-300; }
if [ $T = nexus ]; then W=exponential-media PA=/adminui; php bin/install-legacy-links > /dev/null 2>&1; con ezpublish:legacy:assets_install --symlink --relative --force public > /dev/null 2>&1; fi
con exponential:install $W > "$O/x" 2>&1 || { tail "$O/x"; exit 1; }
for p in exponential exponential-platform-dxp-core legacy-bridge; do composer show se7enxweb/$p | grep ^versions | sed "s/^/$p /"; done
echo "NAME after the installation ($W): $(name)"
if grep -q IbexaDoctrineMigrationsBundle config/bundles.php; then c=0; con ibexa:doctrine:migrations:migrate > "$O/m" 2>&1 || c=$?; echo "NAME after the open platform migrations (exit $c): $(name)"; setname ez_lock; con ibexa:doctrine:migrations:version --delete 'Ibexa\Bundle\RepositoryInstaller\Migration\FixLegacyIdentifiersMigration' > "$O/m" 2>&1; c=0; con ibexa:doctrine:migrations:migrate > "$O/m" 2>&1 || c=$?; echo "NAME after them on a database that had ez_lock (exit $c): $(name)"; else echo "the platform migrations are not registered here"; fi
con assets:install --symlink --relative public > /dev/null 2>&1; con ezpublish:legacybundles:install_extensions --relative > /dev/null 2>&1; con ezpublish:legacy:script bin/php/ezpgenerateautoloads.php > /dev/null 2>&1
mkdir -p trial; cat "$H/legacy.php" > trial/legacy.php; php "$H/platform.php" user "$O/who"
php -S 127.0.0.1:8123 -t public public/index.php > "$O/srv" 2>&1 & s=$!; sleep 3
for n in ez_lock ibexa_lock; do setname $n; echo "===== the group is called $(name)"
 for w in p x; do php tests/DualKernel/symfony_content.php write "lock-$n-$w" "Lock $n $w" > "$O/w"; eval "$w=$(grep -oE 'content [0-9]+' "$O/w" | cut -d' ' -f2)"; done
 php "$H/platform.php" groups; echo " -- locked by the Platform, content $p"; php "$H/platform.php" lock $p; echo " -- seen by Exponential 6"; leg state $p
 echo " -- locked by Exponential 6, object $x"; leg lock $x | grep -E 'object|column|badge'; con cache:pool:clear --all > /dev/null 2>&1; echo " -- seen by the Platform"; php "$H/platform.php" state $x
 echo " -- pages"; php "$H/pages.php" http://127.0.0.1:8123 "$O/who" $n; done; con cache:pool:clear --all > /dev/null 2>&1; echo "===== afterwards, groups in the database: $(name)"; php "$H/platform.php" groups; php "$H/platform.php" state $p; kill $s
true
