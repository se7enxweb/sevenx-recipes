#!/usr/bin/env bash
# others.sh <template folder> a=<recipes> b=<recipes> ...: new projects by composer create-project, then existing ones by composer update
# a today, b changed, c line 4.6 keeps the line of today, d only dxp 3.3 writes it, e the example value counts as not set
set -u; T=$1; shift; O=$RUNNER_TEMP/o; HERE=$(cd "$(dirname "$0")"; pwd); mkdir -p $O; bad=0; declare -A R; for q in "$@"; do R[${q%%=*}]=${q#*=}; done
fail(){ echo "::error::$1"; bad=1; }
D='DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'
cat > $O/sec.php <<'X'
<?php // which secret counts; never prints a value
error_reporting(0); ini_set('display_errors','0'); require 'vendor/autoload.php';
try { (new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env'); $k=new App\Kernel($_SERVER['APP_ENV'],false); $k->boot(); $x=(string)$k->getContainer()->getParameter('kernel.secret');
 $u=''===$x?'EMPTY':($x===getenv('OWN')?'own':($x===getenv('TPL')?'TEMPLATE':($x===($_SERVER['APP_SECRET_GENERATED']??null)||($x===($_SERVER['APP_SECRET']??null)&&preg_match('/^[0-9a-f]{32,}$/',$x))?'generated':'another')));
} catch (\Throwable $e) { preg_match('/not found: "(\w+)"/',$e->getMessage(),$m); $u='stops'.($m?', names '.$m[1]:' '.(new ReflectionClass($e))->getShortName()); }
fwrite(STDOUT,$u);
X
export OWN=$(openssl rand -hex 32) TPL=$(cat $T/.env $T/.env.dev 2>/dev/null | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2- | tr -d "\"'")
state(){ # $1 mark
 for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; rm -rf var/cache/$e; timeout 900 php bin/console cache:clear > $O/$1.$e.cc 2>&1; c=$?; timeout 600 php bin/console list --raw > /dev/null 2>&1; l=$?
  php $HERE/names.php > $O/$1.$e.names 2> $O/$1.$e.n; s=$(php $O/sec.php); echo "    $e: cache:clear $c, list $l, settings $(cat $O/$1.$e.n), without a value: $(tr '\n' ' ' < $O/$1.$e.names); secret: $s"; eval "s_$e='$s' c_$e='$c$l'"; [ $c = 0 ] || grep -vE '^ *$|^\{' $O/$1.$e.cc | head -3 | cut -c1-200; done; unset APP_ENV APP_DEBUG; }
ends(){ python3 - $1 <<'X'
import json,sys
d=json.load(open('composer.json')); d.setdefault('name','se7enxweb/exponential-platform-legacy'); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); u='https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/%s/index.json'%sys.argv[1]
n=s.replace('https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/master/index.json',u).replace('https://api.github.com/repos/se7enxweb/sevenx-recipes/contents/index.json?ref=master',u); assert n!=s
e['endpoint']=json.loads(n); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
}
ran(){ echo "$(grep -c Configuring $1), of them $(grep -oE 'Configuring se7enxweb/(synergy|exponential-platform-dxp) ' $1 | awk '{print $2}' | tr '\n' ' ')"; }
name=$(python3 -c "import json;print(json.load(open('$T/composer.json')).get('name') or 'se7enxweb/exponential-platform-legacy')"); echo "COMPOSER_NO_AUDIT here: $COMPOSER_NO_AUDIT"; echo "template $name, composer.lock: $([ -f $T/composer.lock ] && echo yes || echo no), symfony.lock: $([ -f $T/symfony.lock ] && echo yes || echo no)"
for p in a b; do [ $p != n ] || [ -n "$(grep -E '^APP_SECRET=.' $T/.env 2>/dev/null)" ] || continue
 r=${R[$p]-${R[b]}}; [ $p != n ] || continue; mkdir $O/src_$p; cp -r $T/. $O/src_$p/; rm -rf $O/src_$p/.git; cd $O/src_$p; ends $r; [ $p = n ] && sed -i -E 's/^APP_SECRET=.*/APP_SECRET=/' .env; cd $O
 composer create-project "$name" $p 99.0.0 --repository="{\"type\":\"path\",\"url\":\"$O/src_$p\",\"options\":{\"symlink\":false,\"versions\":{\"$name\":\"99.0.0\"}}}" -n --no-progress --no-ansi > $p.log 2>&1; i=$?
 echo "== new project, $p: exit $i; recipes run: $(ran $p.log)"; [ $i = 0 ] || grep -vE '^ *$|^  - ' $p.log | tail -8 | cut -c1-220; [ -f $p/vendor/autoload.php ] || { fail "$p: no packages"; continue; }
 cd $p; echo "$D" > .env.local; state $p; eval "n_$p='$s_dev/$s_prod'"; [ $p = a ] && ca="$c_dev $c_prod" || { [ "$c_dev $c_prod" = "$ca" ] || fail "new $p: $c_dev $c_prod, today $ca"; for e in dev prod; do x=$(comm -13 $O/a.$e.names $O/$p.$e.names | tr '\n' ' '); [ -z "$x" ] || [ "$e$x" = "prodMAILER_DSN " ] || fail "new $p $e: newly missing: $x"; done; }
 [ "$s_prod" != TEMPLATE ] || [ "$n_a" = "$s_dev/$s_prod" ] || echo "::warning::new $p: the value of the template counts, today $n_a"; done
for w in own_env own_env_local template; do for p in a b; do [ -d $O/a/vendor ] || break; x=$O/x_$p; rm -rf $x; mkdir $x; (cd $O/a; find . -mindepth 1 -maxdepth 1 ! -name vendor ! -name var -exec cp -r {} $x/ \;); cp -r $O/a/vendor $x/vendor; cd $x; mkdir -p var
 for f in .env .env.dev; do [ -f $f ] && sed -i -E '/^###[<>] /d;/^APP_SECRET=/d' $f; done; echo "$D" > .env.local
 case $w in own_env) echo "APP_SECRET=$OWN" >> .env;; own_env_local) echo "APP_SECRET=$OWN" >> .env.local;; template) echo "APP_SECRET=$TPL" >> .env;; esac
 [ $w != template ] || [ -n "$TPL" ] || continue
 [ -z "${R[a]}" ] || sed -i "s#${R[a]}#${R[$p]}#g" composer.json
 python3 - <<'X'
import json
d=json.load(open('composer.json')); k=[1 for q in d.get('authors',[]) if 'name' not in q]
for q in d.get('authors',[]): q.setdefault('name','7x')
json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
if k: print('  (the name of the author was put back)')
X
 python3 -c "
import json; d=json.load(open('symfony.lock')); [d.pop(k,None) for k in('se7enxweb/synergy','se7enxweb/exponential-platform-dxp')]; json.dump(d,open('symfony.lock','w'),indent=4)"
 rm -rf $O/away; mv vendor $O/away; composer update -n --no-progress --no-ansi > $x.log 2>&1; i=$?; echo "== existing project, $w, $p: composer update exit $i; recipes run: $(ran $x.log)"; [ $i = 0 ] || [ -n "${told-}" ] || { told=1; echo "-- output of composer update"; grep -vE "^ *$|^  - " $x.log | tail -40 | sed -E "s/[0-9a-f]{32,}/<hidden>/g;s/(SECRET|PASSPHRASE|PASSWORD|TOKEN)=.*/\1=<hidden>/" | cut -c1-400; }; grep -q 'Configuring se7enxweb/synergy' $x.log || fail "existing $w $p: the synergy recipe did not run, nothing is proven"; state x; [ $p = a ] || echo "x_$w=$s_dev/$s_prod" >> $O/sum
 if [ $p = b ] && [ "$LINE33" = yes ] && [ $w != template ]; then echo "-- composer recipes:install --force --reset, $w"; python3 $HERE/own_in_block.py $w
  composer recipes:install se7enxweb/exponential-platform-dxp --force --reset -n --no-ansi > $O/force.log 2>&1; echo "  exit $?, recipes run: $(ran $O/force.log)"; state f; fi; done; done
echo "== with the changed recipes"; echo "new=$n_b" >> $O/sum; cat $O/sum
want(){ if grep -qx "$1" $O/sum; then echo "  as expected: $1"; else fail "expected $1"; fi; }
want x_own_env_local=own/own
if [ "$LINE33" = yes ]; then want x_own_env=generated/generated; else want x_own_env=own/own; fi
[ "$NEWRUNS" != yes ] || want new=generated/generated
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
