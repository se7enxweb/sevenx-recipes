#!/usr/bin/env bash
# res.sh: se7enxweb/jwt 3.4.7 (branch php-7.3-3.4) where another package asks for lcobucci/jwt. NO exception list anywhere, Composer's check stays on.
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; H=$PWD; php -v | head -1; composer --version | head -1; V=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;'); bad=0
run(){ echo "== $*"; c=0; "$@" > "$H/x" 2>&1 || c=$?; echo "   exit $c"; }
composer config -g --no-plugins allow-plugins true; composer config -g --list 2>/dev/null | grep -iE 'audit|advis|polic' 
git clone -q -b php-7.3-3.4 --depth 1 https://github.com/se7enxweb/jwt "$H/jwt-replace"; git -C "$H/jwt-replace" log --format='%H %s' -1
git clone -q -b 2.17 --depth 1 https://github.com/se7enxweb/FOSHttpCache "$H/fos"; git -C "$H/fos" log --format='%H %s' -1
cp -r "$H/jwt-replace" "$H/jwt-provide"; python3 -I - <<'P'
import json
p='jwt-provide/composer.json'; d=json.load(open(p)); d.pop('replace'); d['provide']={'lcobucci/jwt':'self.version'}; d['conflict']={'lcobucci/jwt':'*'}; json.dump(d,open(p,'w'),indent=4)
P
# project <dir> <jwt repo or -> <require json>
project(){ python3 -I - "$@" <<'P'
import json,sys,os
d,j,req=sys.argv[1:]; h=os.getcwd(); os.makedirs(d); r=[]
if j!='-': r.append({'type':'path','url':h+'/'+j,'options':{'symlink':False,'versions':{'se7enxweb/jwt':'3.4.7'}}})
r.append({'type':'path','url':h+'/fos','options':{'symlink':False,'versions':{'se7enxweb/friendsofsymfony-http-cache':'2.17.1.1'}}})
json.dump({'name':'example/project','type':'project','license':'proprietary','require':json.loads(req),'config':{'allow-plugins':True},'minimum-stability':'stable','prefer-stable':True,'repositories':r},open(d+'/composer.json','w'),indent=4)
P
}
show(){ sed -n '/Problem/,$p' "$H/x" | head -${1:-14} | cut -c1-330; }
res(){ # label dir
 cd "$H/$2"; run composer update --no-install --no-plugins --no-scripts --no-ansi; if [ $c = 0 ]; then echo "RESULT $1: accepted"; else echo "RESULT $1: REFUSED"; show; fi
 [ -f composer.lock ] && python3 -I -c "
import json
for p in json.load(open('composer.lock'))['packages']:
    if 'jwt' in p['name'] or 'http-cache' in p['name']: print('   ',p['name'],p['version'])"; composer audit --locked --no-ansi 2>&1 | grep -iE 'advisor' | head -2; cd "$H"; }
LEX='"lexik/jwt-authentication-bundle":"^2.8"'
echo "#### A. small project: lexik/jwt-authentication-bundle asks for lcobucci/jwt"
for m in replace provide; do project a-$m jwt-$m "{$LEX,\"se7enxweb/jwt\":\"3.4.7\"}"; res "A 3.4.7 with $m" a-$m; done
if [ $V != 7.3 ]; then project a-431 - "{$LEX,\"se7enxweb/jwt\":\"4.3.1\"}"; res "A 4.3.1 as published" a-431; fi
echo "#### B. project on ezplatform-kernel 1.3"
B='"se7enxweb/ezplatform-kernel":"~1.3.47","se7enxweb/ezplatform-http-cache":"~2.3.19","se7enxweb/ezplatform-rest":"~1.3.0","se7enxweb/friendsofsymfony-http-cache":"~2.17.1.1"'
project b-none - "{$B}"; res "B kernel 1.3, FOSHttpCache 2.17.1.1, without our jwt" b-none
for m in replace provide; do project b-$m jwt-$m "{$B,\"se7enxweb/jwt\":\"~3.4.7\"}"; res "B with 3.4.7, $m" b-$m; done
echo "#### C. installed: the provide form"
cat > check.php <<'P'
<?php
error_reporting(-1); require $argv[1].'/vendor/autoload.php';
set_error_handler(function($n,$m,$f){ if($n!==E_USER_DEPRECATED&&strpos($f,'/jwt/')) throw new ErrorException($m); });
use Lcobucci\JWT\{Builder,Parser}; use Lcobucci\JWT\Signer\{Key,Ecdsa\Sha256,Rsa\Sha256 as Rs};
$f=(new ReflectionClass(Parser::class))->getFileName(); $ok=strpos($f,'/se7enxweb/jwt/')!==false; echo $ok?'PASS':'FAIL'," class of our package\n";
$k=function($n){return new Key('file://'.getcwd().'/jwt-replace/test/functional/'.$n);}; $s=new Sha256(); $p=str_repeat("\0",31)."\1";
$x=(new Parser())->parse((string)(new Builder())->permittedFor('a')->getToken($s,$k('ecdsa/private.key'))); $r=(new Builder())->permittedFor('a')->getToken(new Rs(),$k('rsa/private.key'));
foreach(['ECDSA right'=>$x->verify($s,$k('ecdsa/public1.key')),'ECDSA other key'=>!$x->verify($s,$k('ecdsa/public2.key')),'ECDSA R=S=1 refused'=>!$s->verify($p.$p,'x',$k('ecdsa/public1.key')),'RSA right'=>$r->verify(new Rs(),$k('rsa/public.key'))] as $l=>$v) echo $v?'PASS ':'FAIL ',$l,"\n";
P
for m in replace provide; do [ -f b-$m/composer.lock ] && { cd b-$m; run composer install --no-scripts --no-plugins --no-ansi; cd ..; echo "-- $m"; php check.php b-$m; ls b-$m/vendor/lcobucci 2>/dev/null; }; done
echo "#### D. a project that has lcobucci/jwt in its lock gets ours by one command"
curl -s https://repo.packagist.org/p2/lcobucci/jwt.json > "$H/lj.json"
for m in replace provide; do project d-$m jwt-$m "{$LEX}"; cp a-provide/composer.lock d-$m/; cd d-$m; python3 -I - "$H/lj.json" <<'P'
import json,sys
c={}
for v in json.load(open(sys.argv[1]))['packages']['lcobucci/jwt']:
    c.update(v); c={k:x for k,x in c.items() if x!='__unset'}
    if c['version']=='3.4.6': break
c.pop('version_normalized',None); l=json.load(open('composer.lock')); l['packages']=[p for p in l['packages'] if p['name']!='se7enxweb/jwt']+[c]; l['packages'].sort(key=lambda p:p['name']); json.dump(l,open('composer.lock','w'),indent=4)
d=json.load(open('composer.json')); d['require']['se7enxweb/jwt']='~3.4.7'; json.dump(d,open('composer.json','w'),indent=4)
P
 grep -A1 '"name": "lcobucci/jwt"' composer.lock | tr -d '\n'; echo; run composer update se7enxweb/jwt lcobucci/jwt --with-dependencies --no-install --no-plugins --no-scripts --no-ansi; [ $c = 0 ] && { echo "RESULT D $m: works"; grep -E '^  - ' "$H/x"; } || { echo "RESULT D $m: REFUSED"; show; }; cd "$H"; done
exit 0
