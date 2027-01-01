#!/usr/bin/env bash
# live.sh <package:version>: a new project from Packagist with the recipes of master, nothing changed
set -eu; H=$(cd "$(dirname "$0")"; pwd); cd "$RUNNER_TEMP"
composer create-project "$1" p -n --no-progress --no-ansi > c.log 2>&1 || { grep -vE '^ *$|^  - ' c.log | tail -15 | cut -c1-240; exit 1; }
grep -E 'Installing se7enxweb/exponential-platform-[a-z0-9-]+ \(' c.log | head -1; echo "recipes run: $(grep -c Configuring c.log)"; grep -E 'Configuring se7enxweb/(synergy|exponential-platform-dxp|solr|site-bundle) ' c.log
cd p; python3 - <<'Y'
import json
d=json.load(open('symfony.lock')); print({k.split('/')[1]:d[k]['recipe']['ref'][:10] for k in('se7enxweb/synergy','se7enxweb/exponential-platform-dxp') if k in d and 'recipe' in d[k]})
Y
export TPL=$(composer show "${1%%:*}" > /dev/null 2>&1; curl -fsS "https://raw.githubusercontent.com/$2/.env" | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2- | tr -d "\"'" || true)
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local; bad=0
for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; c=0; php bin/console cache:clear > ../cc 2>&1 || c=$?; l=0; php bin/console list --raw > /dev/null 2>&1 || l=$?; n=$(php "$H/names.php" 2>/dev/null | tr '\n' ' '); s=$(php "$H/secret.php"); echo "$e: cache:clear $c, list $l, without a value: $n; secret: $s"; [ "$c$l$s" = 00generated ] || { bad=1; grep -vE '^ *$' ../cc | head -3 | cut -c1-200; }; done
exit $bad
