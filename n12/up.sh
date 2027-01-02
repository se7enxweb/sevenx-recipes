#!/usr/bin/env bash
# up.sh sqlite|mariadb: a project of v1.2.0.19 in dev, updated with the steps of the note
set -u; B=$1; . "$(dirname "$0")/lib.sh"; php -v | head -1; mem 2G; cd "$HOME/plain"; if [ $B = mariadb ]; then maria; U=mysql://root:root@127.0.0.1:3306/exponential; else X='sqlite:///%kernel.project_dir%/var/data.db'; U=sqlite; fi
must composer create-project se7enxweb/$N:v1.2.0.19 p; cd p || exit 1; cp .env .env.local; sed -i "s/^APP_SECRET=.*/APP_SECRET=$(openssl rand -hex 32)/; s|^DATABASE_URL=.*|DATABASE_URL=\"${X//&/\\&}\"|" .env.local
must php bin/console exponential:install exponential-media --no-interaction; must yarn install; must yarn build:dev; must composer ibexa-assets; must php bin/console lexik:jwt:generate-keypair; must php bin/console ibexa:graphql:generate-schema; must php bin/console cache:clear; database; index $U; pages before; cp config/bundles.php "$O/bundles.php"
echo "#### the steps of the note"
git apply --verbose "$H/files.diff" && ok "the lines of the three files"; must composer config --unset extra.runtime.error_handler; must composer update 'se7enxweb/*' --with-all-dependencies --minimal-changes; grep -E '^  - (Upgr|Down|Inst|Remov)|advisor|moved|cache/' "$O/x" | grep -v Extracting | sort -u | cut -c1-150
python3 -I - composer.lock "$W/lock/composer.lock" <<'P'
import json,sys
a,b=({p['name']:p['version'] for k in('packages','packages-dev') for p in json.load(open(f))[k]} for f in sys.argv[1:])
print('other versions than in the template:',{n:(a.get(n),b.get(n)) for n in sorted(set(a)|set(b)) if a.get(n)!=b.get(n)})
P
must composer ibexa-assets; must php bin/console cache:clear; must php bin/console exponential:reindex; index $U; diff "$O/bundles.php" config/bundles.php && ok "config/bundles.php is the same"; grep -c Php82Hide vendor/autoload_runtime.php; must php bin/console ibexa:doctrine:migrations:status; database; pages after; signin; end
