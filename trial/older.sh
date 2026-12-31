#!/usr/bin/env bash
# trial/older.sh <folder with the checkout of a release> <note|repair|noplugins>
set -u; T=$1; K=$2; W=$RUNNER_TEMP/w; d=$W/p; mkdir -p $d; bad=0; C=se7enxweb/exponential-platform-dxp-core; U=se7enxweb/user
c(){ composer "$@" -n --no-progress --no-ansi; }
fail(){ echo "::error::$1"; bad=1; }
git -C $T archive HEAD | tar xf - -C $d; cd $d; git config --global user.name test; git config --global user.email test@example.invalid; git config --global init.defaultBranch main
SE=$(sed -n 's/^SEARCH_ENGINE=//p' .env | tail -1 | tr -d "\"'"); find . \( -type f -o -type l \) | sort > $W/tracked
python3 -I - <<'P'
import json,re
j=json.load(open('composer.json'));j['scripts']['auto-scripts']={}
for e in('post-install-cmd','post-update-cmd'): j['scripts'][e]=[]
open('composer.json','w').write(json.dumps(j,indent=4,ensure_ascii=False)+'\n')
t=open('.env').read()
for k,x in(('APP_ENV','prod'),('MAILER_DSN','smtp://own.example.invalid'),('HTTPCACHE_DEFAULT_TTL','4321'),('CACHE_NAMESPACE','testspace')):
    t,n=re.subn(r'(?m)^%s=.*$'%k,'%s=%s'%(k,x),t)
    if not n: t=t.rstrip('\n')+'\n%s=%s\n'%(k,x)
open('.env','w').write(t)
P
own="prod smtp://own.example.invalid 4321 testspace"
cat > $W/eff.php <<'P'
<?php require 'vendor/autoload.php'; $a=(new Symfony\Component\Dotenv\Dotenv())->parse(file_get_contents('.env')); echo implode(' ',array_map(fn($k)=>$a[$k]??'-',['APP_ENV','MAILER_DSN','HTTPCACHE_DEFAULT_TTL','CACHE_NAMESPACE']));
P
eff(){ e=$(php $W/eff.php); echo "  effective: $e"; [ "${1:-}" != own ] || [ "$e" = "$own" ] || fail "own values do not count"; }
con(){ APP_ENV=prod SEARCH_ENGINE=$SE php bin/console cache:clear --no-warmup --no-debug > $W/cc 2>&1; r1=$?; APP_ENV=prod SEARCH_ENGINE=$SE php bin/console list --raw --no-debug > $W/list 2>&1; r2=$?; echo "cache:clear exit $r1, console list exit $r2, $(wc -l < $W/list) lines, ibexa migrations: $(grep -c ibexa:doctrine:migrations $W/list)"; [ $r1$r2 = 00 ] || { grep -m3 -vE '^\s*$' $W/cc | cut -c1-250; [ "${1:-}" = maybe ] || fail "the console stops"; }; }
st(){ echo "git status:"; git status --short | sed 's/^/  /' | head -${1:-40}; echo "  ($(git status --short | wc -l) lines)"; }
rec(){ echo "exit $2; recipes configured: $(grep -c Configuring $1)"; grep -E '^ +- (Upgrading|Installing|Removing)' $1 | grep -v Extracting | sort -u | head -12 | cut -c1-140; }
blocks(){ grep -nE '###[<>] se7enxweb/(exponential-platform-dxp|synergy) ###' .env; }
c install > $W/i.log 2>&1; r=$?; echo "install exit $r"; [ $r = 0 ] || { tail -15 $W/i.log | cut -c1-250; exit 5; }
git init -q .; git add --force --pathspec-from-file=$W/tracked; git commit -q -m before; echo "files in the commit: $(git ls-files | wc -l)"; st 12; eff own; con maybe
case $K in
note) echo "== step 1"; c update $C $U --no-scripts > $W/u.log 2>&1; r=$?; rec $W/u.log $r; [ $r = 0 ] || fail update; blocks; eff
 echo "== step 2"; git checkout HEAD -- .env config/bundles.php || fail checkout; eff own; [ -z "$(blocks)" ] || fail "block still there"
 echo "== step 3 (step 4 of the guide)"; new='assets config public/favicon.ico public/favicon.png src templates translations :!config/packages/synergy.yaml'
 git ls-files --others --exclude-standard -- $new; to=../added-by-the-update/$(date +%Y%m%d-%H%M%S)
 git ls-files -z --others --exclude-standard -- $new | while IFS= read -r -d '' f; do mkdir -p "$to/$(dirname "$f")" && mv "$f" "$to/$f"; done; st
 echo "== step 4"; c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; [ $r = 0 ] || fail install; grep -q Configuring $W/i2.log && fail "Flex repeats"; con; st; eff own
 git add composer.lock symfony.lock; git commit -q -m "Updated packages"; echo "commit exit $?"; [ -z "$(git status --short)" ] || fail "something is left over"
 echo "== a later update"; c update se7enxweb/doctrine-schema > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; grep -q Configuring $W/u2.log && fail "Flex repeats at a later update"; eff own; st;;
repair) echo "== updated without the steps"; c update $C $U --no-scripts > $W/u.log 2>&1; r=$?; rec $W/u.log $r; [ $r = 0 ] || { grep -m5 -iE 'advisor|problem|conflict' $W/u.log | cut -c1-250; fail update; }; eff
 echo "== the search of the text"; blocks; n=$(blocks | wc -l); echo "blocks: $((n/2))"; [ $n -ge 2 ] || fail "no block found"
 for p in exponential-platform-dxp synergy; do sed -i "\\,^###> se7enxweb/$p ###,,\\,^###< se7enxweb/$p ###,d" .env; done; [ -z "$(blocks)" ] || fail "block still there"
 eff own; echo "left of Flex in .env: $(git diff -- .env | grep -cE '^[+-]($|[^+-])') lines"; git diff -- .env | grep -E '^[+-]' | sed -E 's/=.*/=/' ; con maybe
 echo "== a later update"; c update se7enxweb/doctrine-schema se7enxweb/admin-ui > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; blocks && fail "the blocks came back"; eff own;;
noplugins) c update $C $U --no-plugins > $W/u.log 2>&1; r=$?; rec $W/u.log $r; eff own; st; for x in vendor/autoload_runtime.php; do [ -e $x ] && echo "there: $x" || echo "MISSING: $x"; done; con maybe
 echo "== then a normal composer install"; c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; eff; st; con maybe
 echo "== then a normal update of another package"; c update se7enxweb/doctrine-schema > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; blocks; eff; st;;
esac
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
