#!/usr/bin/env bash
# trial/entries.sh <template folder> <older composer.lock> <package>...: (A) today's template: a real update, what does Flex set up?
# (B) symfony.lock with those entries: new project, container, the same update
set -u; T=$1; OLD=$2; shift 2; PK=("$@"); H=$(cd "$(dirname "$0")" && pwd); O=$RUNNER_TEMP/s; mkdir -p $O/a $O/src $O/out; bad=0
c(){ composer "$@" -n --no-progress --no-ansi; }
fail(){ echo "::error::$1"; bad=1; }
for d in a src; do git -C $T archive HEAD | tar xf - -C $O/$d
python3 -I - $O/$d/composer.json <<'P'
import json,sys
j=json.load(open(sys.argv[1])); s=j.get('scripts',{})
if 'auto-scripts' in s: s['auto-scripts']={}
for e in('post-install-cmd','post-update-cmd','post-create-project-cmd','post-root-package-install','post-autoload-dump'):
    if e in s: print('left out:',e); s[e]=[]
open(sys.argv[1],'w').write(json.dumps(j,indent=4,ensure_ascii=False)+'\n')
P
done
snap(){ (cd $1; find . \( -path ./vendor -o -path ./var -o -path ./node_modules -o -path ./ezpublish_legacy -o -path ./public/bundles \) -prune -o -type f -print0 | sort -z | xargs -0 sha256sum) > $O/$2; }
d(){ diff $O/$1 $O/$2 | grep '^[<>]' | awk '{print "  "$1,$3}' > $O/d; head -60 $O/d; echo "  ($(wc -l < $O/d) lines)"; }
own(){ sed -i 's/^HTTPCACHE_DEFAULT_TTL=.*/HTTPCACHE_DEFAULT_TTL=4321/' .env; echo 'OWN_SETTING=1' >> .env; sha256sum .env > $1; }
cj(){ diff -u $O/cj.before composer.json | cut -c1-200 | head -40; }
upd(){ for p in "${PK[@]}"; do cat composer.json > $O/cj.before; c update $p > $O/$1.u.log 2>&1; rc=$?; n=$(grep -c Configuring $O/$1.u.log); echo "update $p exit $rc; recipes configured: $n"; grep -E '^ +- (Upgrading|Installing|Removing|Downgrading)' $O/$1.u.log | grep -v Extracting | cut -c1-150; snap . $1.after; d $1.before $1.after; cj
 if [ $1 = b ]; then [ $rc = 0 ] || fail "update $p"; [ $n = 0 ] || fail "Flex set up $n recipes"; grep -vE ' \./(composer|symfony)\.lock$' $O/d | grep '\./' && fail "a file of the project changed"; sha256sum -c $O/b.env || fail ".env changed"; fi
 cat $O/$1.after > $O/$1.before; done; }
echo "PART A today"; cd $O/a; cat $OLD > composer.lock; c install > $O/a.i.log 2>&1; echo "install exit $?; recipes configured: $(grep -c Configuring $O/a.i.log)"; tail -3 $O/a.i.log | cut -c1-200; own $O/a.env; snap . a.before; upd a
echo "PART B corrected"; python3 -I $H/mk.py $O/src/symfony.lock $O/a/symfony.lock $O/src $O/out/symfony.lock || exit 5
diff -u $O/src/symfony.lock $O/out/symfony.lock > $O/out/symfony.lock.diff; cat $O/out/symfony.lock > $O/src/symfony.lock
if [ -n "${NO_DISCOVERY:-}" ]; then grep -c '"php-http/discovery": true' $O/src/composer.json; sed -i 's#"php-http/discovery": true#"php-http/discovery": false#' $O/src/composer.json; (cd $O/src; composer validate --no-check-publish --no-check-all 2>&1 | head -4); fi
tar czf $O/src.tgz -C $O src
c create-project --repository='{"type":"package","package":{"name":"t/n","version":"1.0.0","type":"project","dist":{"type":"tar","url":"file://'$O'/src.tgz"}}}' t/n $O/p 1.0.0 > $O/cp.log 2>&1; rc=$?; n=$(grep -c Configuring $O/cp.log); echo "create-project exit $rc; recipes configured: $n"; tail -2 $O/cp.log | cut -c1-200; [ $rc = 0 ] && [ $n = 0 ] || fail "create-project"
cd $O/p || exit 6; own $O/b.env; snap . b.before
export APP_SECRET=$(openssl rand -hex 32) # as the guide asks for; set here so that no file of the project changes
APP_ENV=prod php bin/console cache:clear --no-warmup --no-debug > $O/cc.log 2>&1 || { fail "the container does not build"; grep -v '^ *$' $O/cc.log | head -25 | cut -c1-400; }; tail -2 $O/cc.log | cut -c1-250
APP_ENV=prod php bin/console list --raw --no-debug > $O/list 2>&1; rc=$?; echo "console list exit $rc, $(wc -l < $O/list) lines"; [ $rc = 0 ] || { fail "console list"; cut -c1-400 $O/list | head -20; }; snap . b.x; echo "after the console:"; d b.before b.x
cat $OLD > composer.lock; c install > $O/b.i.log 2>&1; echo "install of the older lock file exit $?; recipes configured: $(grep -c Configuring $O/b.i.log)"; snap . b.before; upd b
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
