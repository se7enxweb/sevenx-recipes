#!/usr/bin/env bash
# trial/notes.sh <template folder> <recipes of master> <changed recipes>
# the mail line is printed at the first setup; the hint on APP_SECRET is in the git diff after --force; the block is recognized again
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/n; mkdir -p $O; bad=0
fail(){ echo "::error::$1"; bad=1; }
c(){ composer "$@" -n --no-progress --no-ansi; }
G="git -c user.name=t -c user.email=t@example.org"; save(){ git add . > /dev/null 2>&1; $G commit -qm "$1" > /dev/null 2>&1; }
MAIL='Set MAILER_DSN in .env.local before the site sends mail in production'; HINT='# If this block replaced your APP_SECRET line, put that line into .env.local'
use(){ python3 - "$1" <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); assert 'sevenx-recipes/master/' in s
e['endpoint']=json.loads(s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1])); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
}
n(){ grep -cF -- "$1" "$2"; }
marks(){ echo "$(n '###> se7enxweb/synergy ###' $1) $(n '###< se7enxweb/synergy ###' $1) $(n "$HINT" $1) $(grep -c '^APP_SECRET_GENERATED=.' $1)"; }
xml(){ for f in phpunit.xml.dist phpunit.dist.xml phpunit.xml; do [ ! -f $f ] || python3 -c "import sys,xml.dom.minidom as m;m.parse(sys.argv[1])" $f || fail "$f is no longer valid XML"; done; }
cp -r $T $O/b; cp -r $T $O/a
echo "== first setup with the changed recipes"
cd $O/b; use $NEW; c update > $O/b.log 2>&1; q=$?; k=$(n "$MAIL" $O/b.log); echo "  composer exit $q, the mail line is printed $k time(s)"; [ $q = 0 ] || { fail "composer stops"; tail -15 $O/b.log | sed -E 's/[0-9a-f]{32,}/<hidden>/g'; }; [ "$k" = 1 ] || fail "the mail line is missing or repeated"
F=; for f in .env .env.dev; do [ -f $f ] && grep -q '^APP_SECRET_GENERATED=' $f && F=$f; done; echo "  the generated secret is in: $F"; [ -n "$F" ] || { fail "no generated secret"; echo "RESULT red"; exit 1; }
m=$(marks $F); echo "  start mark, end mark, hint, secret: $m"; [ "$m" = "1 1 1 1" ] || fail "the block is not complete"; xml
echo "== an existing project installs the recipe again with --force"
cd $O/a; use $OLD; c update > $O/a.log 2>&1; q=$?; echo "  composer exit $q, APP_SECRET lines in $F: $(grep -c '^APP_SECRET=.' $F)"; [ $q = 0 ] || fail "composer stops"
[ -d .git ] || git init -q .; printf '\n/vendor/\n/var/\n' >> .gitignore; sed -i "s#$OLD#$NEW#" composer.json; save project; [ -z "$(git status --short)" ] && git ls-files --error-unmatch $F > /dev/null 2>&1 || fail "the project is not committed"
composer recipes:install se7enxweb/synergy --force -n --no-ansi > $O/f.log 2>&1; echo "  recipes:install --force: exit $?"; git diff -- $F > $O/diff
p=$(n "+$HINT" $O/diff); g=$(grep -c '^-APP_SECRET=.' $O/diff); echo "  git diff $F: hint added $p, APP_SECRET line removed $g"; [ "$p" = 1 ] || fail "the hint is not in the git diff"; [ "$g" = 1 ] || fail "the git diff does not show the removed line"
m=$(marks $F); echo "  start mark, end mark, hint, secret: $m"; [ "$m" = "1 1 1 1" ] || fail "the block was not recognized"; xml; save force
echo "== the same once more: the block is recognized and the generated value stays"
x=$(grep '^APP_SECRET_GENERATED=' $F | sha256sum); composer recipes:install se7enxweb/synergy --force --reset -n --no-ansi > $O/g.log 2>&1; q=$?; z=$(grep -c Configuring $O/g.log); y=$(grep '^APP_SECRET_GENERATED=' $F | sha256sum); m=$(marks $F)
echo "  exit $q, configured $z, marks and lines: $m, generated value $([ "$x" = "$y" ] && echo unchanged || echo changed), $F $(git diff --quiet -- $F && echo unchanged || echo changed)"
[ $q = 0 ] && [ "$z" -ge 1 ] && [ "$m" = "1 1 1 1" ] && [ "$x" = "$y" ] && git diff --quiet -- $F || fail "the second run changed the block"
echo "== control: the two checks notice a missing line"
grep -vF "$MAIL" $O/b.log > $O/b2; grep -vF "$HINT" $O/diff > $O/d2; echo "  without them: $(n "$MAIL" $O/b2) $(n "+$HINT" $O/d2)"; [ "$(n "$MAIL" $O/b2)$(n "+$HINT" $O/d2)" = 00 ] || fail "the checks notice nothing"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
