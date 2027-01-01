#!/usr/bin/env bash
# trial/kept.sh <template folder> <recipes of master> <changed recipes>
# an existing project installs the recipes again with --force and keeps its own settings files: which names lose their value?
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/k; HERE=$(cd "$(dirname "$0")"; pwd); mkdir -p $O; bad=0
fail(){ echo "::error::$1"; bad=1; }
c(){ composer "$@" -n --no-progress --no-ansi; }
G="git -c user.name=t -c user.email=t@example.org"; save(){ git add . > /dev/null 2>&1; $G commit -qm "$1" > /dev/null 2>&1; }
names(){ for e in dev prod; do rm -rf var/cache; APP_ENV=$e APP_DEBUG=0 php bin/console cache:clear > /dev/null 2>&1; q=$?; APP_ENV=$e APP_DEBUG=0 php $HERE/names.php > $O/$1.$e 2> $O/n; echo "  $1, $e: cache:clear exit $q, settings $(tail -1 $O/n), without a value: $(tr '\n' ' ' < $O/$1.$e)"; grep -qE '^[1-9][0-9]* read' $O/n || fail "$1 $e: no setting was read"; done; }
cp -r $T $O/a; cd $O/a; python3 - $OLD <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); assert 'sevenx-recipes/master/' in s
e['endpoint']=json.loads(s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1])); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
c update > $O/a.log 2>&1; echo "recipes of today: composer exit $?, configured $(grep -c Configuring $O/a.log)"
[ -d .git ] || git init -q .; printf '\n/vendor/\n/var/\n/.env.local\n' >> .gitignore; sed -i "s#$OLD#$NEW#" composer.json
S=$(cat .env .env.dev 2>/dev/null | grep -E '^APP_SECRET=.' | tail -1); D='DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'
printf '%s\n%s\n' "$D" "$S" > .env.local; save project; B=$(git rev-parse HEAD); [ -z "$(git status --short)" ] || fail "the project is not committed"
echo "== before, APP_SECRET and DATABASE_URL are in .env.local"; names before
for k in synergy exponential-platform-dxp; do composer recipes:install se7enxweb/$k --force -n --no-ansi > $O/f 2>&1; q=$?; echo "  recipes:install se7enxweb/$k --force: exit $q"; [ $q = 0 ] || fail "$k"; save force; done
git diff $B -- .env .env.dev | grep -E '^-[A-Z][A-Z0-9_]*=' | cut -c2- > $O/lines; echo "  names whose line is gone: $(cut -d= -f1 $O/lines | tr '\n' ' ')"; echo "  settings files replaced: $(git diff --name-only $B -- config | tr '\n' ' ')"
echo "== the site takes all files of the recipes"; names taken
echo "== the site keeps only its own messenger.yaml"; git checkout -q $B -- config/packages/messenger.yaml; names own_messenger; git checkout -q HEAD -- config/packages/messenger.yaml
echo "== the site keeps all its own settings files"; git checkout -q $B -- config; names own_files
for e in dev prod; do echo "  newly without a value, $e: taken: $(comm -13 $O/before.$e $O/taken.$e | tr '\n' ' ')| own messenger.yaml: $(comm -13 $O/before.$e $O/own_messenger.$e | tr '\n' ' ')| own files: $(comm -13 $O/before.$e $O/own_files.$e | tr '\n' ' ')"; done
echo "== the same, and the lines that are gone are put into .env.local"; grep -v '^APP_SECRET=' $O/lines >> .env.local; names own_files_lines
for e in dev prod; do cmp -s $O/before.$e $O/own_files_lines.$e && echo "  $e: same as before" || fail "$e: with the lines put back a name is still missing"; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
