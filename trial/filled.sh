#!/usr/bin/env bash
# trial/filled.sh <template folder> <recipes of master> <changed recipes>
# a site has filled in every setting of the recipes' blocks; what is left of its values after recipes:install --force, with the recipes of today and the changed ones?
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/f; mkdir -p $O; bad=0; fail(){ echo "::error::$1"; bad=1; }
P="synergy exponential-platform-dxp solr site-bundle"; G="git -c user.name=t -c user.email=t@example.org"
cp -r $T $O/a; cd $O/a; python3 - $OLD <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); assert 'sevenx-recipes/master/' in s
e['endpoint']=json.loads(s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1])); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
composer update -n --no-progress --no-ansi > $O/a.log 2>&1; echo "recipes of today: composer exit $?"
python3 - $P > $O/filled <<'X'
import re,sys,os
for f in ('.env','.env.dev'):
    if not os.path.exists(f): continue
    out=[]; k=None
    for l in open(f).read().split('\n'):
        m=re.match(r'###> se7enxweb/(\S+) ###',l)
        if m: k=m[1]
        elif l.startswith('###<'): k=None
        elif k in sys.argv[1:]:
            m=re.match(r'([A-Z][A-Z0-9_]*)=',l)
            if m: l=f'{m[1]}=site_value_of_{m[1].lower()}'; print(f,k,m[1])
        out.append(l)
    open(f,'w').write('\n'.join(out))
X
echo "== filled in by the site"; for k in $P; do echo "  $k: $(awk -v k=$k '$2==k{print $3"("$1")"}' $O/filled | tr '\n' ' ')"; done
[ -s $O/filled ] || fail "nothing was filled in"
[ -d .git ] || git init -q .; printf '\n/vendor/\n/var/\n' >> .gitignore; git add . > /dev/null 2>&1; $G commit -qm project; B=$(git rev-parse HEAD)
for w in today changed; do git reset -q --hard $B; [ $w = today ] && X=--reset || { X=; sed -i "s#$OLD#$NEW#" composer.json; git add .; $G commit -qm recipes; }
 echo "== recipes:install --force, $w"; for k in $P; do composer show --locked se7enxweb/$k > /dev/null 2>&1 || { echo "  $k: not installed here"; continue; }
  composer recipes:install se7enxweb/$k --force $X -n --no-ansi > $O/l 2>&1; q=$?; echo "  $k: exit $q, configured $(grep -c Configuring $O/l)"; [ $q = 0 ] || fail "$w $k"; git add . > /dev/null 2>&1; $G commit -qm force > /dev/null 2>&1; done
 python3 - $O/filled > $O/r.$w <<'X'
import os,sys
t={f:open(f).read().split('\n') for f in('.env','.env.dev') if os.path.exists(f)}
for l in open(sys.argv[1]):
    f,k,n=l.split(); x=[y for y in t[f] if y.startswith(n+'=')]
    r='kept' if any(y.split('=',1)[1]=='site_value_of_'+n.lower() for y in x) else ('line gone' if not x else 'back to the value of the recipe'); print(f'{r}|{k} {n} ({f})')
X
 for r in kept 'back to the value of the recipe' 'line gone'; do echo "  $r: $(grep "^$r|" $O/r.$w | cut -d'|' -f2 | tr '\n' ',')"; done; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
