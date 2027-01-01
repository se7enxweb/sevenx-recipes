#!/usr/bin/env bash
# res.sh: projects on ezplatform-kernel 1.3 with FOSHttpCache 2.17.1.1 and jwt 3.4.7. Part B has NO exception list; part E names where one is used. Composer's check is always on.
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; H=$PWD; php -v | head -1; composer --version | head -1
run(){ echo "== $*"; c=0; "$@" > "$H/x" 2>&1 || c=$?; echo "   exit $c"; }; composer config -g --no-plugins allow-plugins true
git clone -q -b php-7.3-3.4 https://github.com/se7enxweb/jwt jwt; git -C jwt log --format='%H %s' -1
git clone -q -b 2.17 --depth 1 https://github.com/se7enxweb/FOSHttpCache fos; git -C fos log --format='%H %s' -1
git clone -q -b 1.1.11 --depth 1 https://github.com/se7enxweb/flysystem fly 2>/dev/null; python3 -I - <<'P'
import json
p='fly/composer.json'; d=json.load(open(p)); d.pop('replace'); d['provide']={'league/flysystem':'self.version'}; d['conflict']=dict(d.get('conflict') or {},**{'league/flysystem':'*'}); json.dump(d,open(p,'w'),indent=4)
P
# project <dir> <with changed flysystem: 1/0> <require json> <config of Legacy 3.3: 1/0>
project(){ python3 -I - "$@" <<'P'
import json,sys,os
d,fly,req,leg=sys.argv[1:]; h=os.getcwd(); os.makedirs(d+'/src')
V={'jwt':('se7enxweb/jwt','3.4.7'),'fos':('se7enxweb/friendsofsymfony-http-cache','2.17.1.1')}
if fly=='1': V['fly']=('se7enxweb/flysystem','1.1.12')
c={'allow-plugins':True}
if leg=='1': c=json.load(open('legacy33.json'))['config']; c.pop('platform',None)
o={'name':'example/project','type':'project','license':'proprietary','require':json.loads(req),'config':c,'minimum-stability':'stable','prefer-stable':True,'repositories':[{'type':'path','url':h+'/'+k,'options':{'symlink':False,'versions':{n:v}}} for k,(n,v) in V.items()]}
json.dump(o,open(d+'/composer.json','w'),indent=4)
P
}
res(){ cd "$H/$2"; run composer update --no-install --no-plugins --no-scripts --no-ansi; if [ $c = 0 ]; then echo "RESULT $1: accepted"; else echo "RESULT $1: REFUSED"
  echo "   because of advisories:"; grep -oE 'found [^ ]+ but these were not loaded, because they are affected by security advisories \([^)]*\)' "$H/x" | sed 's/ but these.*advisories/ :/' | sort -u | cut -c1-260; sed -n '/Problem/,$p' "$H/x" | grep -v 'affected by security' | cut -c1-260 | head -14; fi
 [ -f composer.lock ] && { python3 -I -c "
import json
for p in json.load(open('composer.lock'))['packages']:
    if any(x in p['name'] for x in('jwt','http-cache','flysystem','twig','psr-http-message-bridge','graphql-php','ezplatform-kernel','synergy')): print('   ',p['name'],p['version'])"; composer audit --locked --no-ansi 2>&1 | grep -iE 'advisor' | head -2; }; cd "$H"; }
K='"se7enxweb/ezplatform-kernel":"~1.3.47","se7enxweb/ezplatform-http-cache":"~2.3.19","se7enxweb/ezplatform-rest":"~1.3.0","se7enxweb/friendsofsymfony-http-cache":"~2.17.1.1","se7enxweb/jwt":"~3.4.7"'
echo "#### B. kernel 1.3, NO exception list"
project b0 0 "{$K}" 0; res "B packages as published" b0
project b1 1 "{$K}" 0; res "B flysystem with provide" b1
cat > fos.php <<'P'
<?php
require getcwd().'/vendor/autoload.php';
use FOS\HttpCache\SymfonyCache\{CacheEvent,CacheInvalidation,PurgeListener,PurgeTagsListener,UserContextListener};
foreach ([FOS\HttpCache\CacheInvalidator::class,FOS\HttpCache\ResponseTagger::class,PurgeTagsListener::class,UserContextListener::class] as $c) { $f=(new ReflectionClass($c))->getFileName(); echo strpos($f,'/se7enxweb/friendsofsymfony-http-cache/')?'PASS ':'FAIL ',$c,"\n"; }
new UserContextListener(); new PurgeTagsListener(); new FOS\HttpCacheBundle\FOSHttpCacheBundle();
class K extends Symfony\Component\HttpKernel\HttpCache\HttpCache implements CacheInvalidation { use FOS\HttpCache\SymfonyCache\EventDispatchingHttpCache; function fetch(Symfony\Component\HttpFoundation\Request $request, $catch = false): Symfony\Component\HttpFoundation\Response { return parent::fetch($request, $catch); } }
class App implements Symfony\Component\HttpKernel\HttpKernelInterface { public $n = 0; function handle(Symfony\Component\HttpFoundation\Request $r, $t = 1, $c = true): Symfony\Component\HttpFoundation\Response { $this->n++; return (new Symfony\Component\HttpFoundation\Response('page '.$this->n, 200, ['Cache-Tags' => 'l2']))->setPublic()->setSharedMaxAge(600); } }
use Symfony\Component\HttpFoundation\{Request,Response};
$s=new Toflar\Psr6HttpCacheStore\Psr6Store(['cache_directory'=>sys_get_temp_dir().'/fos'.getmypid()]);
$k=new K($a=new App(),$s); $k->addSubscriber(new PurgeTagsListener());
$k->handle(Request::create('http://example.com/a')); $x=$k->handle(Request::create('http://example.com/a'))->getContent();
echo $x==='page 1'&&$a->n===1?'PASS':'FAIL'," page comes from the cache ($x)\n";
$q=Request::create('http://example.com/','PURGETAGS'); $q->headers->set('X-Cache-Tags','l2'); $c=$k->handle($q)->getStatusCode();
$x=$k->handle(Request::create('http://example.com/a'))->getContent(); echo $c===200&&$x==='page 2'?'PASS':'FAIL'," page is new after the purge by tag ($c, $x)\n";
P
cat > jwt.php <<'P'
<?php
error_reporting(-1); require $argv[1].'/vendor/autoload.php';
set_error_handler(function($n,$m,$f){ if($n!==E_USER_DEPRECATED&&strpos($f,'/jwt/')) throw new ErrorException($m); });
use Lcobucci\JWT\{Builder,Parser}; use Lcobucci\JWT\Signer\{Key,Ecdsa\Sha256,Rsa\Sha256 as Rs};
$f=(new ReflectionClass(Parser::class))->getFileName(); $ok=strpos($f,'/se7enxweb/jwt/')!==false; echo $ok?'PASS':'FAIL'," class of our package\n";
$k=function($n){return new Key('file://'.getcwd().'/jwt/test/functional/'.$n);}; $s=new Sha256(); $p=str_repeat("\0",31)."\1";
$x=(new Parser())->parse((string)(new Builder())->permittedFor('a')->getToken($s,$k('ecdsa/private.key'))); $r=(new Builder())->permittedFor('a')->getToken(new Rs(),$k('rsa/private.key'));
foreach(['ECDSA right'=>$x->verify($s,$k('ecdsa/public1.key')),'ECDSA other key'=>!$x->verify($s,$k('ecdsa/public2.key')),'ECDSA R=S=1 refused'=>!$s->verify($p.$p,'x',$k('ecdsa/public1.key')),'RSA right'=>$r->verify(new Rs(),$k('rsa/public.key'))] as $l=>$v) echo $v?'PASS ':'FAIL ',$l,"\n";
P
if [ -f b1/composer.lock ]; then cd b1; run composer install --no-scripts --no-plugins --no-ansi; [ $c = 0 ] || tail -15 "$H/x"; php -d error_reporting=8191 ../fos.php 2>&1 | head -12; cd ..; php jwt.php b1; ls b1/vendor/lcobucci b1/vendor/friendsofsymfony b1/vendor/league 2>/dev/null
 cd b1; run composer update --no-scripts --no-plugins --no-ansi; echo "   a second update: $(git diff --no-index --quiet composer.lock composer.lock && grep -E '^(Nothing|  - )' "$H/x" | head -3)"; cd ..; fi
echo "#### J. tests of the correction without the correction"
cd jwt; run composer update --no-progress; vendor/bin/phpunit 2>&1 | grep -E '^(Tests:|OK)'; F=$(git log --format=%H --grep='^Fixed: Malformed ECDSA' -1); git checkout -q $F~1 -- src; git diff --cached --stat | tail -3; vendor/bin/phpunit 2>&1 | grep -E '^(Tests:|OK|[0-9]+\) |hex2bin|Invalid sig|Lcobucci.*Exception|.*ConversionFailed)' | head -30; git checkout -q HEAD -- .; cd ..
echo "#### E. exponential-platform-dxp 3.3 with the published Twig versions"
R=$(python3 -I - <<'P'
import json
x=json.load(open('dxp33.json')); r=x['require']; r.update({'se7enxweb/twig':'~3.11.9 || ~3.19.6','se7enxweb/jwt':'~3.4.7 || ~4.3.1','se7enxweb/friendsofsymfony-http-cache':'~2.17.1.1'}); print(json.dumps(r))
P
)
project e1 0 "$R" 1; res "E with the exception list of Legacy 3.3" e1
project e2 1 "$R" 0; res "E without any exception list, flysystem with provide" e2
exit 0
