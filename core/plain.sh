#!/usr/bin/env bash
# plain.sh new|update <template> <version> <diff or -> <install type> <packages>: the commands of the note and nothing else, in an
# environment without any variable of the workflow, in the default environment (dev), without a database until the project has one
set -u; M=$1 T=$2 V=$3 D=$4 WT=$5 ALL=$6; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
plain(){ echo "== $*"; c=0; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; grep -E 'Executing script|ecipe|advisor|WARN|abandon' "$O/x" | sort -u | cut -c1-170 | head -30; [ $c = 0 ] && ok "$1 $2 ${3:0:60}" || { no "$1 $2 ${3:0:60}"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)|Deprecated' | tail -40 | cut -c1-400; }; }
echo "the environment of the commands:"; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 env | cut -c1-120; php -v | head -1; composer --version; php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'
cd "$HOME/plain"; git config --global user.email t@example.com; git config --global user.name t
if [ "$D" != - ]; then ( cd "$GITHUB_WORKSPACE/src"; patch -p1 < "$H/$D.diff"; mv .git "$O/git" ) && ok "the new lock" || no "the new lock"
  plain composer create-project "se7enxweb/$T:$V" p --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$T\":\"$V\"}}}"
else plain composer create-project "se7enxweb/$T:$V" p; fi
[ -f p/composer.json ] || { echo "RESULT red"; exit 1; }; cd p
echo "   APP_ENV of the project: $(grep -hE '^APP_ENV' .env .env.local 2>/dev/null | tr '\n' ' ')  DATABASE_URL set: $(grep -hcE '^DATABASE_URL' .env)"; ls -d var/cache/* 2>/dev/null
plain php bin/console about
plain php bin/console cache:clear
peak(){ c=0; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 PEAK="$O/peak" php -d memory_limit=-1 -d auto_prepend_file="$H/peak.php" "$@" > "$O/n" 2>&1 < /dev/null || c=$?; echo "   exit $c, without a limit: $*"; [ $c = 0 ] || sed 's/\x1b\[[0-9;]*m//g' "$O/n" | grep -vE '^ *$' | tail -12 | cut -c1-300; }
mv var/cache "$O/cache.$RANDOM"; peak bin/console cache:clear; peak bin/console cache:clear; mv var/cache "$O/cache.$RANDOM"; peak bin/console cache:clear --env=prod; peak bin/console cache:clear --env=prod; echo "HIGHEST USE, in this order:"; cat "$O/peak"
# what every project has to say itself: its database
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
plain php bin/console exponential:install "$WT" --no-interaction
if [ $M = update ]; then
  if grep -q layouts-core <<< "$ALL" && grep -q '"netgen/layouts-core"' symfony.lock; then python3 -I -c "import json;d=json.load(open('symfony.lock'));d.pop('netgen/layouts-core');open('symfony.lock','w').write(json.dumps(d,indent=4)+chr(10))"; fi
  plain composer update $ALL --with-dependencies
  grep -q IbexaDoctrineMigrationsBundle config/bundles.php || { python3 -I "$H/line.py" && echo "   the line of the bundle added"; }
fi
plain php bin/console cache:clear
plain php bin/console ibexa:doctrine:migrations:migrate --no-interaction
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
