#!/usr/bin/env bash
# trial/accept.sh <template folder> <recipes of master> <changed recipes>
# a project accepts the changed recipe; the console in production without MAILER_DSN
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/t; mkdir -p $O; bad=0
r(){ timeout 900 php "$@"; }
c(){ composer "$@" -n --no-progress --no-ansi; }
fail(){ echo "::error::$1"; bad=1; }
endpoint(){ python3 - "$1" <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); assert 'sevenx-recipes/master/' in s
e['endpoint']=json.loads(s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1])); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
}
cp -r $T $O/a; cp -r $T $O/b; (cd $O/a; endpoint $OLD); (cd $O/b; endpoint $NEW)
# the file of the template with its new default; an existing project (a) keeps its own
cat > $O/eff.php <<'X'
<?php // prints which secret counts, never the value
error_reporting(0); ini_set('display_errors','0'); require 'vendor/autoload.php';
try { (new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env'); $v=$_SERVER['APP_SECRET']??null; $n=null===$v?'not set':($v===getenv('OWN')?'own':(''===$v?'empty':'another'));
 $k=new App\Kernel($_SERVER['APP_ENV'],false); $k->boot(); $c=$k->getContainer(); $x=$c->getParameter('kernel.secret'); $g=$_SERVER['APP_SECRET_GENERATED']??null;
 $w=fn($y)=>$y===getenv('OWN')?'own':(null===$y||''===$y?'empty':($y===$g?'generated':'another')); $u=$w($x);
 if ($c->has('lexik_jwt_authentication.encoder')) { [$h,$p,$sig]=explode('.',$c->get('lexik_jwt_authentication.encoder')->encode(['username'=>'t','exp'=>time()+60])); $sig=base64_decode(strtr($sig,'-_','+/')); $f='another';
  foreach(['own'=>getenv('OWN'),'generated'=>$g,'the same another'=>$x] as $q=>$y) if (is_string($y)&&''!==$y&&hash_equals(hash_hmac('sha256',"$h.$p",$y,true),$sig)) { $f=$q; break; } $u.=", tokens signed with: $f"; } else $u.=', tokens: not readable';
} catch (\Throwable $e) { preg_match('/not found: "(\w+)"/',$e->getMessage(),$m); $u='stops'.($m?', names '.$m[1]:' '.get_class($e)); }
fwrite(STDOUT,"APP_SECRET $n, used: $u");
X
room(){ local m=$(df -Pm $O | awk 'NR==2{print $4}'); echo "  [disk: $m MB free, $1]"; [ $m -gt 5000 ] || { fail "too little room on the disk before: $1"; echo "RESULT red"; exit 6; }; }
copy(){ room "copy $2"; mkdir $O/$2; (cd $O/$1; find . -mindepth 1 -maxdepth 1 ! -name vendor -exec cp -r {} $O/$2/ \;); cp -al $O/$1/vendor $O/$2/vendor; } # vendor as links: it is only read there, an update gets a new one
sec(){ for e in dev prod; do APP_ENV=$e APP_DEBUG=0 php bin/console cache:clear > $O/sec 2>&1; q=$?; printf "$e: $(APP_ENV=$e APP_DEBUG=0 php $O/eff.php 2>/dev/null), cache:clear exit $q; "; done; }
D='DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'

cd $O/a; c update > $O/a.log 2>&1; echo "a, recipes of today: composer exit $?, recipes configured $(grep -c Configuring $O/a.log)"
cd $O/b; cat $O/a/composer.lock > composer.lock; c update > $O/b.log 2>&1; echo "b, changed recipes: composer exit $?, recipes configured $(grep -c Configuring $O/b.log)"
echo "== a project whose generated APP_SECRET is in use accepts a recipe again: composer recipes:install <package> --force"
names(){ for f in .env .env.dev .env.local; do [ -f $f ] && echo "    $f: $(grep -oE '^APP_SECRET(_GENERATED)?=' $f | tr -d '=' | tr '\n' ' ')"; done; }
G="git -c user.name=t -c user.email=t@example.org"; save(){ git add . > /dev/null 2>&1; $G commit -qm "$1" > /dev/null 2>&1; }
force(){ for k in se7enxweb/synergy se7enxweb/exponential-platform-dxp; do composer recipes:install $k --force $RESET -n --no-ansi > $O/fo.log 2>&1; q=$?; echo "  recipes:install $k --force: exit $q, configured $(grep -c Configuring $O/fo.log)"; [ $q = 0 ] && grep -q Configuring $O/fo.log || { fail "the recipe was not installed again"; grep -v '^ *$' $O/fo.log | tail -8 | cut -c1-200 | sed -E 's/[0-9a-f]{32,}/<hidden>/g'; }; echo "    the note is shown: $(grep -c 'this recipe again with' $O/fo.log)"; echo "    settings replaced: $(git status --short -- config/packages/framework.yaml config/packages/lexik_jwt_authentication.yaml | awk '{print $2}' | tr '\n' ' ')"; [ $w = changed_not_committed ] || save force; done; }
for w in today changed changed_line_kept changed_not_committed changed_own_settings; do copy a x_$w; cd $O/x_$w; [ -d .git ] || git init -q .
 [ -f .gitignore ] && grep -q '^/vendor/' .gitignore || printf '/vendor/\n/var/\n/.env.local\n/node_modules/\n/public/bundles/\n' >> .gitignore
 RESET=; [ $w = today ] && RESET=--reset; echo "$D" > .env.local; export OWN=$(cat .env .env.dev 2>/dev/null | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2); [ ${#OWN} -ge 32 ] || fail 'no generated secret in the project'
 [ $w = today ] || sed -i "s#$OLD#$NEW#" composer.json
 echo " $w:"; echo "  before: $(sec)"; names
 [ $w = changed_line_kept ] && { echo "APP_SECRET=$OWN" >> .env.local; echo "  the line is copied to .env.local first"; }
 [ $w = changed_not_committed ] || { save project; [ -z "$(git status --short)" ] || { fail "the project is not committed"; git status --short | head -5; }; }
 force
 # the site keeps its own two settings files and takes the rest of the recipe
 [ $w = changed_own_settings ] && { git checkout -q HEAD~2 -- config/packages/framework.yaml config/packages/lexik_jwt_authentication.yaml && echo "  the former settings files are put back"; }
 x=$(sec); echo "  after, with the compiled cache of before: $x"; rm -rf var/cache; x=$(sec); echo "  after, with an empty cache: $x"; names; [ $w = changed ] && { echo "APP_SECRET=$OWN" >> .env.local; rm -rf var/cache; y=$(sec); echo "  the line is put into .env.local afterwards: $y"; [ "$(grep -o 'used: own' <<< "$y" | wc -l)" = 2 ] || fail "the line put back does not count"; }; eval "k_$w=\$(grep -o 'used: own' <<< \"\$x\" | wc -l)"; done; unset OWN
echo "  environments in which the former secret still counts, of 2: today $k_today, changed $k_changed, line kept $k_changed_line_kept, not committed $k_changed_not_committed, own settings files $k_changed_own_settings"
[ "$k_changed_line_kept" = 2 ] || fail "the line kept by the site does not count"
echo "== a new project in production without MAILER_DSN and without a command of its own that sends mail"
for p in a b; do copy $p l_$p; cd $O/l_$p; { echo "$D"; echo APP_SECRET=0123456789abcdef0123456789abcdef; } > .env.local
 for k in cache:clear list lint:container "help mailer:test"; do [ "$k" = "help mailer:test" ] && m=1 || m=0; APP_ENV=prod APP_DEBUG=0 php bin/console $k > $O/l 2>&1; q=$?; echo "  $p: console $k: exit $q $(grep -m1 -oE 'not found: "[A-Z_]+"|is not defined' $O/l)"; [ $m = 1 ] && { [ $p = a ] || [ $q = 0 ] || grep -qE 'not found: "MAILER_DSN"|is not defined|no commands defined' $O/l || fail "the mail command stops for another reason"; } || eval "l_$p=\"\${l_$p-}\$q \""; done; done
[ "$l_a" = "$l_b" ] || fail "the console in production differs: today $l_a, changed $l_b"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
