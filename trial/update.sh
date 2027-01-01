#!/usr/bin/env bash
# update.sh <template folder>: why composer update ends with an error; recipes of today, nothing changed in the template
set -u; T=$1; O=$RUNNER_TEMP/u; mkdir -p $O; echo "COMPOSER_NO_AUDIT here: $COMPOSER_NO_AUDIT; $(php -r 'echo PHP_VERSION;')"
hide(){ sed -E 's/[0-9a-f]{32,}/<hidden>/g;s/(SECRET|PASSPHRASE|PASSWORD|TOKEN)=.*/\1=<hidden>/'; }
show(){ echo "== $1: exit $2"; [ $2 = 0 ] || { grep -nE 'returned with|^Script |Executing script|\[KO\]|\[OK\]|Problem [0-9]|PHP Fatal' $3 | hide | head -30 | cut -c1-300; echo "-- last lines"; grep -vE '^ *$' $3 | tail -45 | hide | cut -c1-420; }; }
cp -r $T $O/p; cd $O/p; rm -rf .git
composer install -n --no-progress --no-ansi > $O/i.log 2>&1; show "composer install, as it comes" $? $O/i.log
composer update -n --no-progress --no-ansi > $O/u1.log 2>&1; show "composer update, without DATABASE_URL of its own, no database" $? $O/u1.log
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local
composer update -n --no-progress --no-ansi > $O/u2.log 2>&1; show "composer update, SQLite set, no database yet" $? $O/u2.log
python3 -c "
import json; print('scripts:',json.dumps(json.load(open('composer.json')).get('scripts',{}))[:1500])"
timeout 900 php bin/console exponential:install exponential-oss --no-interaction > $O/inst.log 2>&1; r=$?; [ $r = 0 ] || { timeout 900 php bin/console ibexa:install --no-interaction > $O/inst.log 2>&1; r=$?; }; show "installation of the database" $r $O/inst.log
composer update -n --no-progress --no-ansi > $O/u3.log 2>&1; show "composer update, database installed" $? $O/u3.log
exit 0
