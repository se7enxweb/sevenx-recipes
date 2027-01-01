#!/usr/bin/env bash
# others.sh <template folder> <recipes of master> <changed recipes>: a new project of a template that brings its own files
# c = line 4.6 keeps the line of today, e = an example value counts as not set; x_ = existing project
# a = recipes of master, b = changed recipes, n = changed recipes and an empty APP_SECRET line in the .env of the template
set -u; T=$1; OLD=$2; NEW=$3; LINE=$4; EX=$5; O=$RUNNER_TEMP/o; HERE=$(cd "$(dirname "$0")"; pwd); mkdir -p $O; bad=0
fail(){ echo "::error::$1"; bad=1; }
cat > $O/sec.php <<'X'
<?php // which secret counts; never prints a value
error_reporting(0); ini_set('display_errors','0'); require 'vendor/autoload.php';
$tpl=getenv('TPL');
try { (new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env'); $k=new App\Kernel($_SERVER['APP_ENV'],false); $k->boot(); $x=$k->getContainer()->getParameter('kernel.secret');
 $g=$_SERVER['APP_SECRET_GENERATED']??null; $u=''===(string)$x?'empty':($x===$tpl?'the line of the template':($x===$g?'generated (APP_SECRET_GENERATED)':($x===($_SERVER['APP_SECRET']??null)&&preg_match('/^[0-9a-f]{32,}$/',$x)?'generated (APP_SECRET)':'another')));
} catch (\Throwable $e) { preg_match('/not found: "(\w+)"/',$e->getMessage(),$m); $u='stops'.($m?', names '.$m[1]:' '.get_class($e).' '.substr($e->getMessage(),0,160)); }
fwrite(STDOUT,$u);
X
export TPL=$(cat $T/.env $T/.env.dev 2>/dev/null | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2- | tr -d "\"'")
for p in a b n c e; do case $p in c|e) grep -q "5\.4\." composer.json $T/composer.json 2>/dev/null || continue;; esac; [ $p != n ] || [ -n "$(grep -E '^APP_SECRET=.' $T/.env 2>/dev/null)" ] || continue
 cp -r $T $O/$p; cd $O/$p; rm -rf .git; case $p in a) R=$OLD;; c) R=$LINE;; e) R=$EX;; *) R=$NEW;; esac; [ $p = n ] && sed -i -E 's/^APP_SECRET=.*/APP_SECRET=/' .env
 python3 - $R <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); n=s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1]).replace('https://api.github.com/repos/se7enxweb/sevenx-recipes/contents/index.json?ref=master','https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/%s/index.json'%sys.argv[1]); assert n!=s
e['endpoint']=json.loads(n); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
 cp .env $O/$p.env 2>/dev/null || : > $O/$p.env; [ $p != a ] && [ ! -f composer.lock ] && cp $O/a/composer.lock .
 find . -type f | sort > $O/$p.f1; composer install -n --no-progress --no-ansi > $O/$p.log 2>&1; i=$?
 echo "== $p: composer install exit $i; recipes: $(grep -oE 'Configuring se7enxweb/(synergy|exponential-platform-dxp|solr|site-bundle)[^:]*' $O/$p.log | tr '\n' ';')(all $(grep -c Configuring $O/$p.log))"; [ $i = 0 ] || grep -vE '^ *$|^  - ' $O/$p.log | tail -14 | cut -c1-260
 [ -f vendor/autoload.php ] || { fail "$p: no packages"; continue; }
 python3 -c "
import json; d=json.load(open('symfony.lock')); print('  symfony.lock:',{k.split('/')[1]:d[k].get('recipe',{}).get('version','entry') for k in d if k.split('/')[-1] in('synergy','exponential-platform-dxp','solr','site-bundle')})" 2>/dev/null
 echo "  .env, lines that came or went (names): $(diff $O/$p.env .env | grep -E '^[<>] [A-Z#]' | sed -E 's/=.*/=/;s/^([<>]) /\1/' | tr '\n' ' ' | cut -c1-1500)"
 [ -f .env.dev ] && echo "  .env.dev: $(grep -oE '^(APP_[A-Z_]+|###.*)' .env.dev | tr '\n' ' ')"
 echo "  new settings files: $(find . -type f | sort | comm -13 $O/$p.f1 - | grep '^./config/' | tr '\n' ' ')"
 echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local
 for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; rm -rf var/cache/$e
  timeout 900 php bin/console cache:clear > $O/$p.$e.cc 2>&1; c=$?; timeout 600 php bin/console list --raw > $O/$p.$e.l 2>&1; l=$?
  php $HERE/names.php > $O/$p.$e.names 2> $O/$p.$e.n; echo "  $e: cache:clear exit $c, list exit $l; settings $(cat $O/$p.$e.n), without a value: $(tr '\n' ' ' < $O/$p.$e.names); secret used: $(php $O/sec.php)"
  [ $c = 0 ] || grep -vE '^ *$|^\{' $O/$p.$e.cc | head -5 | cut -c1-260; eval "r_${p}_$e='$c $l'"
  if [ $p != a ]; then eval "q=\$r_a_$e"; [ "$q" = "$c $l" ] || fail "$p $e: cache:clear and list $c $l, today $q"; x=$(comm -13 $O/a.$e.names $O/$p.$e.names | tr '\n' ' '); [ -z "$x" ] || [ "$e$x" = "prodMAILER_DSN " ] || fail "$p $e: newly missing: $x"; fi
  php bin/console debug:container --env-vars 2>/dev/null | grep -E 'APP_SECRET|MAILER_DSN|TRUSTED|SHARE|INVALIDATE' | sed -E 's/"[^"]*"/<set>/g' | tr -s ' ' | sed 's/^/     /'; php bin/console debug:container lexik_jwt_authentication.key_loader.raw --show-arguments 2>/dev/null | grep -oE '%env\([^)]*\)%' | sort -u | sed 's/^/     web tokens read /'
 done; unset APP_ENV APP_DEBUG; done
echo "== existing project: own secret, symfony.lock without synergy and dxp, composer install as in a deployment"
export OWN=$(openssl rand -hex 32)
sed "s/'generated (APP_SECRET)'/(\$x===getenv('OWN')?'own':'generated (APP_SECRET)')/" $O/sec.php > $O/sec2.php
for w in env env_local; do for p in a b c e; do [ -d $O/$p/vendor ] || continue; x=$O/x_$p; rm -rf $x; mkdir $x; (cd $O/a; find . -mindepth 1 -maxdepth 1 ! -name vendor ! -name var -exec cp -r {} $x/ \;); cd $x; mkdir -p var
 for k in framework mailer messenger; do [ -f $T/config/packages/$k.yaml ] || true; done
 for f in .env .env.dev; do [ -f $f ] && sed -i -E '/^###[<>] /d;/^APP_SECRET=/d' $f; done
 echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local; [ $w = env ] && echo APP_SECRET=$OWN >> .env || echo APP_SECRET=$OWN >> .env.local
 case $p in a) R=$OLD;; b) R=$NEW;; c) R=$LINE;; e) R=$EX;; esac; sed -i "s#$OLD#$R#g" composer.json
 python3 -c "
import json; d=json.load(open('symfony.lock')); [d.pop(k,None) for k in('se7enxweb/synergy','se7enxweb/exponential-platform-dxp')]; json.dump(d,open('symfony.lock','w'),indent=4)"
 composer install -n --no-progress --no-ansi > $x.log 2>&1; i=$?; echo "  own secret in $w, recipes $p: install exit $i, $(grep -c 'Configuring se7enxweb/synergy' $x.log) time synergy recipe; $(for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; rm -rf var/cache/$e; php bin/console cache:clear > /dev/null 2>&1; echo -n "$e: cache:clear exit $?, secret used: $(php $O/sec2.php); "; done)"; unset APP_ENV APP_DEBUG; done; done
echo "packages of a and b differ: $(diff <(cd $O/a; composer show --locked 2>/dev/null) <(cd $O/b; composer show --locked 2>/dev/null) | grep -c '^[<>]')"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
