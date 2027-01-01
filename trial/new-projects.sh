#!/usr/bin/env bash
# trial/new-projects.sh <template folder> <recipes of master> <changed recipes>
# (a) new project with the recipes of master, (b) with the changed ones, PostgreSQL without DATABASE_CHARSET,
# (c) an existing project whose symfony.lock lacks the two entries
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/t; HERE=$(cd "$(dirname "$0")"; pwd); mkdir -p $O; bad=0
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
if [ -f $O/b/config/packages/trusted_proxies.yaml ]; then curl -fsSL https://raw.githubusercontent.com/se7enxweb/exponential-platform-legacy/1139e4de4838e44099431d2da1fcad52aa498f66/config/packages/trusted_proxies.yaml > $O/tp.yaml && grep -q "'127.0.0.1'" $O/tp.yaml || fail 'template file'; cp $O/tp.yaml $O/b/config/packages/trusted_proxies.yaml; fi
why(){ grep -m1 -oE 'Environment variable not found: "[A-Z_]+"|non-existent [a-z]+ "[^"]+"|[A-Za-z\\]+Exception' $1; }
con(){ local p=$1 e=$2; shift 2; local f=$O/$p.$e.$(echo "$*" | tr -c 'a-zA-Z0-9\n' _); APP_ENV=$e r bin/console "$@" --no-interaction > $f 2>&1; rc=$?; echo "  $e console $*: exit $rc $(why $f)"; }
dump(){ # $1 project, $2 mark: resolved parameters, environment names with values and defaults, services
 for e in dev prod; do for k in "--parameters --format=json" "--env-vars" "--format=json --show-hidden"; do APP_ENV=$e r bin/console debug:container $k > $O/dump.$1.$2.$e.$(echo $k | tr -dc 'a-z') 2> $O/dump.err || echo "  dump $2 $e $k failed: $(grep -v '^ *$' $O/dump.err | head -4 | tr '\n' ' ' | cut -c1-200)"; done; done; }
probe(){ mkdir -p src/Command; cat > src/Command/MailProbeCommand.php <<'X'
<?php
namespace App\Command;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\InputInterface;
use Symfony\Component\Console\Output\OutputInterface;
use Symfony\Component\Mailer\MailerInterface;
use Symfony\Component\Mime\Email;
#[\Symfony\Component\Console\Attribute\AsCommand(name: 'app:mail-probe')]
class MailProbeCommand extends Command
{
    private $mailer;
    public function __construct(MailerInterface $mailer) { $this->mailer = $mailer; parent::__construct(); }
    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $this->mailer->send((new Email())->from('a@example.org')->to('b@example.org')->subject('t')->text('t'));
        $output->writeln('SENT');
        return 0;
    }
}
X
printf 'services:\n    App\\Command\\MailProbeCommand: {autowire: true, autoconfigure: true}\n' > config/packages/zz_mail_probe.yaml
composer show --locked egulias/email-validator > /dev/null 2>&1 && echo "  egulias/email-validator: there" || { echo "  egulias/email-validator: missing, added for the test of the mail"; c require egulias/email-validator --no-scripts > $O/ev.log 2>&1 || { tail -5 $O/ev.log; fail "email-validator"; }; }
}
web(){ (cd public; APP_ENV=$2 r -S 127.0.0.1:18$3 index.php > $O/$1.$2.web 2>&1) & sleep 3
 for u in / /login /admin; do echo "  $2 GET $u: $(curl -s -m 90 -o $O/$1.page -w '%{http_code}' http://127.0.0.1:18$3$u) $(grep -oE '<title>[^<]{0,140}' $O/$1.page | head -1 | tr '\n' ' ')"; done; grep -m2 -oE '(Uncaught|CRITICAL).{0,300}' $O/$1.$2.web; ls var/log 2>/dev/null | head -3; grep -h -m2 -oE 'CRITICAL.{0,300}' var/log/*.log 2>/dev/null; pkill -f "127.0.0.1:18$3 index.php"; wait; }
need(){ [ $1 = a ] || [ $rc = 0 ] || fail "$1: $2"; }
secret(){ # without any APP_SECRET prod may stop, but only by naming it
 [ $rc = 0 ] && return; v=$(grep -ohE 'not found: \\*"[A-Z_]+' $O/$1.prod.$2 | grep -oE '[A-Z_]+$' | sort -u | tr '\n' ' '); echo "  stops because these are missing: $v"; [ $1 = a ] || [ "$v" = "APP_SECRET " ] || { [ "$2" != cache_clear___no_debug ] && { [ "$v" = "MAILER_DSN " ] || [ "$v" = "APP_SECRET MAILER_DSN " ]; }; } || { fail "$1: stops for another reason"; grep -vE '^ *$|^\{' $O/$1.prod.$2 | head -5 | cut -c1-250; }; }
new(){ # $1 project, $2 recipes, $3 port: the documented installation
 cd $O/$1; echo "== ($1) recipes $2"; [ $1 = b ] && cat $O/a/composer.lock > composer.lock
 c update > $O/$1.log 2>&1; rc0=$?; echo "composer exit $rc0; recipes configured $(grep -c Configuring $O/$1.log)"; [ $rc0 = 0 ] && [ -f bin/console ] || { tail -20 $O/$1.log | cut -c1-300; exit 5; }
 for f in .env .env.dev; do [ -f $f ] && echo "  $f: $(grep -oE '^[A-Z][A-Z0-9_]*=' $f | tr -d '=' | tr '\n' ' ')"; done
 grep -A5 'Set.* these values' $O/$1.log
 probe; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local
 echo " without APP_SECRET and MAILER_DSN:"; con $1 dev cache:clear; need $1 "dev without values"; con $1 dev app:mail-probe; need $1 "mail in dev"; [ $rc = 0 ] || grep -m2 -vE '^ *$|^\{' $O/$1.dev.app_mail_probe | cut -c1-250; con $1 prod cache:clear --no-debug; secret $1 cache_clear___no_debug; con $1 prod list --no-debug; secret $1 list___no_debug
 APP_ENV=prod r bin/console app:mail-probe --no-debug > /dev/null 2>&1
 echo " documented: APP_ENV=prod, APP_SECRET, DATABASE_URL in .env.local"; cp .env .env.local; { echo APP_ENV=prod; echo APP_DEBUG=0; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; } >> .env.local
 con $1 prod cache:clear; need $1 "prod cache:clear"; con $1 prod list; [ $1 = a ] || [ $rc = 0 ] || [ "$(grep -ohE 'not found: \\*"[A-Z_]+' $O/$1.prod.list | grep -oE '[A-Z_]+$' | sort -u)" = MAILER_DSN ] || fail "$1: prod list"; con $1 prod lint:container; con $1 prod exponential:install exponential-oss; need $1 "documented installation"; con $1 prod assets:install --symlink --relative public; con $1 prod app:mail-probe; [ $1 = b ] && { [ $rc != 0 ] && grep -q 'not found: .*MAILER_DSN' $O/b.prod.app_mail_probe || { fail "prod did not refuse the mail for want of MAILER_DSN"; tail -5 $O/b.prod.app_mail_probe | cut -c1-300; }; }; web $1 prod $3; dump $1 new; }
new a $OLD 81; new b $NEW 82
echo "== versions of a and b: $(diff <(cd $O/a; composer show --locked) <(cd $O/b; composer show --locked) | grep -c '^[<>]') different"
echo "== (1) a against b: parameters of a new project, names that are missing, who reads the names that left .env"
hide(){ sed -E 's/[0-9a-f]{32,}/<hidden>/g;s#/t/[ab]/#/t/X/#g;s#/t/[ab]"#/t/X"#g;s#\\/t\\/[ab]#/t/X#g'; }
for e in dev prod; do echo "  $e parameters:"; diff <(hide < $O/dump.a.new.$e.parametersformatjson | grep -vE 'container.build_|build_time' | sort) <(hide < $O/dump.b.new.$e.parametersformatjson | grep -vE 'container.build_|build_time' | sort) | grep '^[<>]' | cut -c1-220 | head -60; for p in a b; do (cd $O/$p; rm -rf var/cache; APP_ENV=$e APP_DEBUG=0 r bin/console cache:clear > /dev/null 2>&1; APP_ENV=$e APP_DEBUG=0 php $HERE/names.php > $O/names.$e.$p 2> $O/names.n; echo "  $e $p: settings $(cat $O/names.n), without a value: $(tr '\n' ' ' < $O/names.$e.$p)"; grep -qE '^[1-9][0-9]* read' $O/names.n) || fail "$e $p: no setting was read, the check says nothing"; done; x=$(comm -13 $O/names.$e.a $O/names.$e.b | tr '\n' ' '); w=; [ $e = prod ] && w='MAILER_DSN '; [ "$x" = "$w" ] || fail "$e: new project lacks: $x (expected: $w)"; done
for n in TRUSTED_PROXIES HTTPCACHE_VARNISH_INVALIDATE_TOKEN HTTPCACHE_PURGE_TYPE HTTPCACHE_TRANSLATION_AWARE_ENABLED DATABASE_VERSION SESSION_HANDLER_ID SESSION_SAVE_PATH IBEXA_EDITION MESSENGER_TRANSPORT_DSN APP_SHARE_DIR DEFAULT_URI APP_SECRET; do echo "  $n:"; (cd $O/b; grep -rnE "\\b$n\\b" vendor config src bin public/index.php --include='*.php' --include='*.yaml' --include='*.yml' --include='*.xml' --include=console 2>/dev/null | grep -viE '/tests?/|/docs?/|phpunit|\.github' | sed -E 's/^([^:]+:[0-9]+): */    \1 /' | cut -c1-200 | head -8); done
echo "== a against b: files"; diff <(cd $O/a; find . \( -path ./vendor -o -path ./var -o -path ./node_modules -o -path ./public \) -prune -o -type f -print | sort) <(cd $O/b; find . \( -path ./vendor -o -path ./var -o -path ./node_modules -o -path ./public \) -prune -o -type f -print | sort)
echo "== PostgreSQL 16, no DATABASE_CHARSET set by the site"; 
docker run -d --rm --name pg -p 127.0.0.1:5432:5432 -e POSTGRES_HOST_AUTH_METHOD=trust postgres:16 > /dev/null || fail "PostgreSQL did not start"
q(){ docker exec pg psql -U postgres -At "$@" 2>&1; }
for i in $(seq 30); do q -c 'select 1' > /dev/null && sleep 2 && q -c 'select 1' > /dev/null && break; sleep 2; done
df -h $O | tail -1
pgtest(){ # $1 project, $2 mark, $3 port; .env.local without DATABASE_CHARSET
 cd $O/$1; echo " $2: DATABASE_CHARSET in .env: $(grep -c '^DATABASE_CHARSET=' .env)"; q -c "create database $2" > /dev/null
 { echo APP_ENV=prod; echo APP_DEBUG=0; echo "APP_SECRET=$(openssl rand -hex 32)"; echo "DATABASE_URL=\"postgresql://postgres@127.0.0.1:5432/$2?serverVersion=16&charset=utf8\""; } > .env.local
 con $1 prod cache:clear; con $1 prod exponential:install exponential-oss; [ $rc = 0 ] || { grep -vE '^ *$|^\{' $O/$1.prod.exponential_install_exponential_oss | tail -60 | cut -c1-400; [ $2 != pg_changed ] || fail "PostgreSQL: the changed recipe does not install"; }
 cat $O/$1.prod.exponential_install_exponential_oss > $O/$2.install 2>/dev/null; echo "  tables $(q -d $2 -c "select count(*) from pg_tables where schemaname='public'"), content objects $(q -d $2 -c 'select count(*) from ezcontentobject' | head -1) $(q -d $2 -c 'select count(*) from ibexa_content' | head -1)"; web $1 prod $3
 docker exec pg pg_dump -U postgres -s $2 2>/dev/null | grep -vE '^(--|.(un)?restrict |$)' > $O/$2.schema; }
grep -q '^DATABASE_CHARSET=' $O/a/.env && cp $O/a/.env $O/a.env.full
pgtest a pg_today 83
grep -v '^DATABASE_CHARSET=' $O/a.env.full > $O/a/.env; pgtest a pg_today_without_name 84; cat $O/a.env.full > $O/a/.env
pgtest b pg_changed 85
for m in pg_today_without_name pg_changed; do cmp -s $O/pg_today.schema $O/$m.schema && echo "  schema of $m same as pg_today ($(wc -l < $O/$m.schema) lines)" || echo "  schema of $m differs from pg_today: $(diff $O/pg_today.schema $O/$m.schema | grep -c '^[<>]') lines"; done
docker stop -t 5 pg > /dev/null 2>&1
echo "== (c) existing project"; cd $O; cp -r a c; cd c; mkdir -p $O/c-var; mv var/cache $O/c-var/
# a working project with its own values, without two lines that its configuration does not need
sed -E '/^(DATABASE_VERSION|TRUSTED_PROXIES)=/d; s/^MAILER_DSN=.*//; s/^CACHE_NAMESPACE=.*/CACHE_NAMESPACE=own_space/; s/^HTTPCACHE_DEFAULT_TTL=.*/HTTPCACHE_DEFAULT_TTL=4321/' $O/a.env.full > .env; { echo OWN_SETTING=1; echo 'MAILER_DSN=smtp://127.0.0.1:9'; } >> .env
{ cat .env; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo APP_SECRET=0123456789abcdef0123456789abcdef; } > .env.local
python3 -I - composer.json symfony.lock <<'X'
import json,sys
j=json.load(open(sys.argv[1])); s=j.get('scripts',{})
if 'auto-scripts' in s: s['auto-scripts']={}
for e in('post-install-cmd','post-update-cmd'):
    if e in s: s[e]=[]
open(sys.argv[1],'w').write(json.dumps(j,indent=4,ensure_ascii=False)+'\n')
j=json.load(open(sys.argv[2])); print('entries taken out:',[k for k in('se7enxweb/synergy','se7enxweb/exponential-platform-dxp') if j.pop(k,None) is not None]); open(sys.argv[2],'w').write(json.dumps(j,indent=4)+'\n')
X
snap(){ find . \( -path ./vendor -o -path ./var -o -path ./node_modules -o -path ./public/bundles \) -prune -o -type f -print0 | sort -z | xargs -0 sha256sum > $O/snap.$1; }
con c dev cache:clear; [ $rc = 0 ] || { fail "the project does not work before the update"; grep -v '^ *$' $O/c.dev.cache_clear | head -12 | cut -c1-300; }; con c prod cache:clear; dump c before; con c prod app:mail-probe; sed -i "s#$OLD#$NEW#" composer.json; grep -c "$NEW" composer.json; mkdir -p $O/env.before; cp .env $O/env.before/; [ -f .env.dev ] && cp .env.dev $O/env.before/; snap 1
mv vendor $O/c-vendor-before; c update > $O/c.log 2>&1; echo "update exit $?; $(grep Configuring $O/c.log | sed 's/^ *//' | tr '\n' ';')"; snap 2
echo "files changed:"; diff $O/snap.1 $O/snap.2 | grep '^[<>]' | awk '{print "  "$1,$3}' | tee $O/changed; awk '{print "  "substr($2,3)}' $O/changed > $O/files
con c dev cache:clear; con c prod cache:clear; dump c after; con c prod app:mail-probe
same=1; for f in $O/dump.c.before.*; do g=${f/before/after}; sed -i -E '/container.build_/d;/build_time/d;s/[ -]{2,}/ /g' $f $g; [ ${f##*.} = envvars ] || [ $(wc -l < $f) -gt 1000 ] || fail "nothing to compare in ${f##*before.}"; cmp -s $f $g && echo "  same: ${f##*before.} ($(wc -l < $f) lines)" || { same=0; echo "  DIFFERENT: ${f##*before.}"; diff $f $g | grep -v SECRET | cut -c1-160 | head -12; }; done
for f in .env .env.dev; do [ ! -f $O/env.before/$f ] || cmp -s $O/env.before/$f $f || fail "$f of the existing project was changed"; done; [ $same = 1 ] || fail "The existing project changed"
grep -q '^  \.env' $O/files && { grep '^  \.env' $O/files | sort -u; for f in .env .env.dev; do diff $O/a/$f $f | sed -E 's/=.*/=/'; done > $O/envdiff; git diff --no-index --stat $O/env.before/.env .env; cmp -s $O/env.before/.env .env; echo "  .env.dev, names only:"; diff $O/env.before/.env.dev .env.dev | grep '^[<>]' | sed -E 's/=.*/=/' | sed 's/^/  /'; }
cd $O; missing(){ grep -ohE 'nvironment variable not found: \\*"[A-Z_]+' "$@" | grep -oE '[A-Z_]+$' | sort -u | tr '\n' ' '; }
clean(){ cd $O; rm -rf v.* aside.* img.* g_* o_* n_* bo_* ru tpo_* tp_* "$@"; }
room(){ local m=$(df -Pm $O | awk 'NR==2{print $4}'); echo "  [disk: $m MB free, $1]"; [ $m -gt 5000 ] || { fail "too little room on the disk before: $1"; echo "RESULT red"; exit 6; }; }
copy(){ room "copy $2"; mkdir $O/$2; (cd $O/$1; find . -mindepth 1 -maxdepth 1 ! -name vendor -exec cp -r {} $O/$2/ \;); cp -al $O/$1/vendor $O/$2/vendor; } # vendor as links: it is only read there, an update gets a new one
image(){ # $1 project, $2 mark: an image is built without a secret: composer install --no-dev with its scripts, then cache:clear, both in prod
 copy $1 img.$2; cd $O/img.$2; mkdir $O/aside.$2; mv .env.local var $O/aside.$2/ 2>/dev/null; mkdir var; mv vendor src/Command/MailProbeCommand.php config/packages/zz_mail_probe.yaml $O/aside.$2/
 APP_ENV=prod APP_DEBUG=0 composer install --no-dev -n --no-progress --no-ansi > $O/img.$2.i 2>&1; i=$?; APP_ENV=prod APP_DEBUG=0 php bin/console cache:clear > $O/img.$2.c 2>&1; k=$?
 APP_ENV=prod APP_DEBUG=0 php bin/console list --raw > $O/img.$2.l 2>&1; l=$?; echo "  $2: install --no-dev exit $i, cache:clear exit $k, list exit $l; missing: $(missing $O/img.$2.[icl]); APP_SECRET in .env: $(grep -E '^APP_SECRET=' .env | sed -E 's/=.+/=<value>/')"; eval "res_$2=$i$k$l"
 [ $i = 0 ] || grep -iE 'not found|returned with error|\[KO\]|Error' $O/img.$2.i | grep -v '^{' | head -4 | cut -c1-250; [ $k = 0 ] || grep -vE '^ *$|^\{' $O/img.$2.c | head -6 | cut -c1-250; }
old(){ # $1 name: a project from today's recipes whose symfony.lock lacks the two entries
 clean e f; copy a $1; cd $O/$1; cat $O/a.env.full > .env; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local
 python3 -I - <<'X'
import json
j=json.load(open('symfony.lock')); [j.pop(k,None) for k in('se7enxweb/synergy','se7enxweb/exponential-platform-dxp')]; open('symfony.lock','w').write(json.dumps(j,indent=4)+'\n')
X
}
upd(){ room "update $1"; sed -i "s#$OLD#$NEW#" composer.json; mv vendor $O/v.$1; c update > $O/$1.u 2>&1; echo "  $1: update exit $?, recipes configured $(grep -c Configuring $O/$1.u)"; grep -q Configuring $O/$1.u || fail "$1: no recipe was set up, so nothing is proven"; git diff --no-index --stat $O/a/.env.dev .env.dev 2>/dev/null | tail -1; }
clean c c-vendor-before c-var; df -h $O | tail -1; echo "== (d) an image built without a secret"; image a new_today; image b new_changed
old e; image e existing_before; cd $O/e; upd e; image e existing_after
old f; sed -i '/^APP_SECRET=/d' .env .env.dev; image f existing_without_secret_before; cd $O/f; upd f; image f existing_without_secret_after
[ "$res_existing_before" = "$res_existing_after" ] || fail "an existing project behaves differently in an image"
[ "$res_existing_without_secret_before" = "$res_existing_without_secret_after" ] || fail "an existing project without a secret behaves differently in an image"
[ "${res_new_today%?}" = "${res_new_changed%?}" ] || fail "a new project: the image build without a secret differs"
[ "$res_new_today" = "$res_new_changed" ] || echo "::warning::A new project built as an image without a secret: today $res_new_today, changed $res_new_changed"
echo "== (e) the own secret of an existing project, before and after"
own=0123456789abcdef0123456789abcdef; export OWN=$own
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
sec(){ for e in dev prod; do APP_ENV=$e APP_DEBUG=0 php bin/console cache:clear > $O/sec 2>&1; q=$?; printf "$e: $(APP_ENV=$e APP_DEBUG=0 php $O/eff.php 2>/dev/null), cache:clear exit $q; "; done; }
for w in env env_local server; do old g_$w; sed -i '/^APP_SECRET=/d' .env; [ $w = env ] && echo APP_SECRET=$own >> .env; [ $w = env_local ] && echo APP_SECRET=$own >> .env.local; [ $w = server ] && export APP_SECRET=$own
 x1=$(sec); upd g_$w; x2=$(sec); unset APP_SECRET; echo "  $w before: $x1"; echo "  $w after:  $x2"; [ "$x1" = "$x2" ] || fail "the secret in $w"; done
echo "== (f) an older project: no marks of the recipes in .env and .env.dev, own secret"
for w in env env_local server; do for v in today changed; do n=o_${w}_$v; old $n; for q in .env .env.dev; do [ -f $q ] && sed -i -E '/^APP_SECRET=/d;/^###[<>] /d' $q; done; [ $w = env ] && echo APP_SECRET=$own >> .env; [ $w = env_local ] && echo APP_SECRET=$own >> .env.local; [ $w = server ] && export APP_SECRET=$own
 x1=$(sec); if [ $v = today ]; then mv vendor $O/v.$n; c update > $O/$n.u 2>&1; echo "  $n: update exit $?, recipes configured $(grep -c Configuring $O/$n.u)"; else upd $n; fi; x2=$(sec); unset APP_SECRET; echo "  $w, $v recipes: before $x1 after $x2"; eval "y_${w}_$v='$x2'"
 [ "$x1" = "$x2" ] || { [ $v = today ] && echo "  (that is today's behavior)" || fail "older project: the own secret in $w is replaced or outranked"; }; done; done
echo "== (g) a new project: which secret counts, and the test environment"
for p in a b; do for w in none env_local server; do clean e f; copy $p n_${p}_$w; cd $O/n_${p}_$w; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local; [ $w = env_local ] && echo APP_SECRET=$own >> .env.local; [ $w = server ] && export APP_SECRET=$own
 x=$(sec); echo "  $p, own secret: $w: $x"; [ $p = a ] || [ $w = none ] || [ "$(grep -o 'used: own' <<< "$x" | wc -l)" = 2 ] || fail "new project: the own secret in $w does not count"
 if [ $w = none ]; then for k in cache:clear "list --raw"; do APP_ENV=test php bin/console $k > $O/test.$p 2>&1; q=$?; echo "  $p, test: console $k exit $q; missing: $(missing $O/test.$p)"; eval "t_$p=\${t_$p-}$q"; done; APP_ENV=prod php bin/console debug:container lexik_jwt_authentication.key_loader.raw --show-arguments 2>/dev/null | grep -oE '%env\([^)]*\)%' | sort -u | sed 's/^/  the key of the web tokens reads /'; fi; unset APP_SECRET; done; done
echo "== (2) FrameworkBundle last, the bundle of the web tokens first"
for p in a b; do clean; copy $p bo_$p; cd $O/bo_$p; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local; echo APP_SECRET=$own >> .env.local
 php -r '$b=require "config/bundles.php"; $f="Symfony\\Bundle\\FrameworkBundle\\FrameworkBundle"; $l="Lexik\\Bundle\\JWTAuthenticationBundle\\LexikJWTAuthenticationBundle"; $x=$b[$f]; $y=$b[$l]; unset($b[$f],$b[$l]); $b=[$l=>$y]+$b+[$f=>$x]; file_put_contents("config/bundles.php","<?php\nreturn ".var_export($b,true).";\n"); echo "  first ".array_key_first($b).", last ".array_key_last($b)."\n";'
 x=$(sec); echo "  $p: $x"; [ $p = a ] && xa=$x || { [ "$(grep -o 'used: own, tokens signed with: own' <<< "$x" | wc -l)" = 2 ] && [ "$(grep -o 'exit [0-9]*' <<< "$x")" = "$(grep -o 'exit [0-9]*' <<< "$xa")" ] || fail "the order of the bundles matters: today $xa"; }; grep -vE '^ *$|^\{' $O/sec | head -3 | cut -c1-250; done
echo "== (3) composer recipes:update in a project of today's recipes that uses its generated value"
clean; copy a ru; cd $O/ru; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local; export OWN=$(cat .env .env.dev | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2)
sed -i "s#$OLD#$NEW#" composer.json; printf '/vendor/\n/var/\n/.env.local\n/node_modules/\n/public/bundles/\n' >> .gitignore; git init -q . && git add . && git -c user.name=t -c user.email=t@example.org commit -qm t
echo "  before: $(sec)"; for k in se7enxweb/synergy se7enxweb/exponential-platform-dxp; do composer recipes:update $k --no-interaction --no-ansi > $O/ru.log 2>&1; echo "  recipes:update $k exit $?"; grep -vE '^ *$' $O/ru.log | hide | head -12 | cut -c1-220 | sed 's/^/    /'; git status --short | head -20 | sed 's/^/    /'; git diff --cached -U0 -- .env .env.dev | grep -E '^[+-][A-Z#]' | sed -E 's/=.*/=/;s/^/    /'; git -c user.name=t -c user.email=t@example.org commit -qam t; done
echo "  after: $(sec)"; export OWN=$own
echo "== (4) trusted proxies"
cat > $O/tp.php <<'X'
<?php error_reporting(0); require 'vendor/autoload.php';
try { (new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env'); $k=new App\Kernel('prod',false); $k->boot(); $c=$k->getContainer();
 $v=$c->hasParameter('kernel.trusted_proxies')?$c->getParameter('kernel.trusted_proxies'):null; fwrite(STDOUT,null===$v||''===$v||[]===$v?'none':(is_array($v)?implode(',',$v):$v));
} catch (\Throwable $e) { fwrite(STDOUT,'stops: '.get_class($e)); }
X
tp(){ APP_ENV=prod APP_DEBUG=0 php bin/console cache:clear > /dev/null 2>&1; APP_ENV=prod APP_DEBUG=0 php $O/tp.php; }
D='DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'
for p in a b; do copy $p tp_$p; cd $O/tp_$p; { echo "$D"; echo APP_SECRET=$own; } > .env.local; u=$(tp); echo TRUSTED_PROXIES=10.1.2.3 >> .env.local; l=$(tp); { echo "$D"; echo APP_SECRET=$own; } > .env.local; v=$(TRUSTED_PROXIES=10.4.5.6 tp); e=$(TRUSTED_PROXIES= tp)
 echo "  new project $p: nothing set $u; own in .env.local $l; own on the server $v; empty on the server $e"; [ $p = a ] && ta="$u $l $v $e" || { [ "$u $l $v $e" = "$ta" ] || fail "trusted proxies of a new project: today $ta"; }; done
for w in recipe_line own_line no_line; do old tpo_$w; echo APP_SECRET=$own >> .env.local; [ $w = recipe_line ] || sed -i -E '/^TRUSTED_PROXIES=/d;/^###[<>] /d' .env; [ $w = own_line ] && echo TRUSTED_PROXIES=10.1.2.3 >> .env
 x1="$(tp), server $(TRUSTED_PROXIES=10.4.5.6 tp)"; upd tpo_$w; x2="$(tp), server $(TRUSTED_PROXIES=10.4.5.6 tp)"; echo "  existing project, $w: before $x1; after $x2"; [ "$x1" = "$x2" ] || fail "trusted proxies of an existing project"; done
[ "$t_a" = "$t_b" ] || fail "the test environment behaves differently: today $t_a, changed $t_b"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
