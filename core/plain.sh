#!/usr/bin/env bash
# plain.sh new|update <template> <version> <diff or -> <install type> <packages>: the commands of the note and nothing else, in an
# environment without any variable of the workflow, in the default environment (dev), without a database until the project has one
set -u; M=$1 T=$2 V=$3 D=$4 WT=$5 ALL=$6; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
plain(){ echo "== $*"; c=0; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; grep -E 'Executing script|ecipe|advisor|WARN|abandon' "$O/x" | sort -u | cut -c1-170 | head -30; [ $c = 0 ] && ok "$1 $2 ${3:0:60}" || { no "$1 $2 ${3:0:60}"; sed 's/\x1b\[[0-9;]*m//g' "$O/x" | grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)|Deprecated' | tail -40 | cut -c1-400; }; }
echo "the environment of the commands:"; env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 env | cut -c1-120; php -v | head -1; composer --version; php -r 'echo "memory_limit ", ini_get("memory_limit"), "\n";'
cd "$HOME/plain"; git config --global user.email t@example.com; git config --global user.name t
if [ "$D" != - ]; then ( cd "$GITHUB_WORKSPACE/src"; if [ -d "$H/../cl/$D" ]; then \cp -r "$H/../cl/$D"/. .; git diff --stat; else patch -p1 < "$H/$D.diff"; fi; mv .git "$O/git" ) && ok "the new lock" || no "the new lock"
  plain composer create-project "se7enxweb/$T:$V" p --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$T\":\"$V\"}}}"
else plain composer create-project "se7enxweb/$T:$V" p; fi
[ -f p/composer.json ] || { echo "RESULT red"; exit 1; }; cd p
ls public/assets/translations 2>/dev/null | wc -l | sed 's/^/   files of the translations for the browser: /'; grep -rhoE "GTM-[A-Z0-9]+" config/app/server/dev/app.yaml | wc -l | sed 's/^/   tags named in the development settings: /'
echo "   APP_ENV of the project: $(grep -hE '^APP_ENV' .env .env.local 2>/dev/null | tr '\n' ' ')  DATABASE_URL set: $(grep -hcE '^DATABASE_URL' .env)"; ls -d var/cache/* 2>/dev/null
echo "   packages of ours that are not releases:"; composer show 2>/dev/null | grep se7enxweb | grep -E ' dev-|[0-9x]-dev' | awk '{print "     "$1" "$2}'; composer show 2>/dev/null | grep -E 'se7enxweb/(jwt|twig|synergy|friendsofsymfony-http-cache|exponential-platform-dxp-core) ' | awk '{print "   "$1" "$2}'
plain php bin/console about
plain php bin/console cache:clear
need(){ for n in 128 160 192 224 256 320 384 448 512 768 1024; do env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 php -d memory_limit=${n}M "$@" > "$O/n" 2>&1 < /dev/null && { echo "   NEEDS $n MB or less: $*"; return; }; done; echo "   NEEDS more than 1024 MB: $*"; }
case "$(php -r 'echo ini_get("memory_limit");')" in -1) ;; *) need bin/console cache:clear; need bin/console cache:clear --env=prod;; esac
# what every project has to say itself: its database
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
plain php bin/console exponential:install "$WT" --no-interaction
if [ $M = update ]; then
  if grep -q layouts-core <<< "$ALL" && grep -q '"netgen/layouts-core"' symfony.lock; then python3 -I -c "import json;d=json.load(open('symfony.lock'));d.pop('netgen/layouts-core');open('symfony.lock','w').write(json.dumps(d,indent=4)+chr(10))"; fi
  plain composer update $ALL --with-dependencies
  grep -q IbexaDoctrineMigrationsBundle config/bundles.php || { python3 -I "$H/line.py" && echo "   the line of the bundle added"; }
fi
plain php bin/console cache:clear
if php bin/console list ibexa:doctrine --raw 2>/dev/null | grep -q "^ibexa:doctrine:migrations:migrate"; then plain php bin/console ibexa:doctrine:migrations:migrate --no-interaction; else echo "   no ibexa:doctrine:migrations:migrate in this project"; fi
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
