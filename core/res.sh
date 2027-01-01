#!/usr/bin/env bash
# res.sh: an existing project on kernel 1.3 with FOSHttpCache 2.16.2 in its lock: the added line and the command of the note. Composer's check stays on.
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; H=$PWD; bad=0; php -v | head -1; composer --version | head -1
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; run(){ echo "== $*"; c=0; "$@" > "$H/x" 2>&1 || c=$?; echo "   exit $c"; }
composer config -g --no-plugins allow-plugins true
git clone -q https://github.com/se7enxweb/FOSHttpCache "$H/fos"; git -C "$H/fos" checkout -q 5dd7d5360af7e5cdb49952f02065c497afa3f81d; git -C "$H/fos" log --oneline -1
mkdir p; python3 -I - "$H/fos" <<'P'
import json,sys
c=json.load(open('legacy33.json'))['config']; c.pop('platform',None)
json.dump({'name':'example/project','type':'project','license':'proprietary','require':{'symfony/flex':'^1.17 || ^2','se7enxweb/ezplatform-kernel':'~1.3.47','se7enxweb/ezplatform-http-cache':'~2.3.19','se7enxweb/friendsofsymfony-http-cache':'~2.17.1.1'},'autoload':{'psr-4':{'App\\':'src/'}},'config':c,'minimum-stability':'stable','prefer-stable':True,'extra':{'symfony':{'allow-contrib':True}},'repositories':[{'type':'path','url':sys.argv[1],'options':{'symlink':False,'versions':{'se7enxweb/friendsofsymfony-http-cache':'2.17.1.1'}}}]},open('p/composer.json','w'),indent=4)
P
cd p; mkdir -p src config; run composer update --no-install --no-plugins --no-scripts --no-ansi; [ $c = 0 ] && ok "packages found" || { no "packages"; tail -20 "$H/x"; exit 1; }
# The lock as it was before the advisory: the original package 2.16.2 in place of ours
curl -s https://repo.packagist.org/p2/friendsofsymfony/http-cache.json > "$H/fos.json"; python3 -I - "$H/fos.json" <<'P'
import json,sys
c={}
for v in json.load(open(sys.argv[1]))['packages']['friendsofsymfony/http-cache']:
    c.update(v); c={k:x for k,x in c.items() if x!='__unset'}
    if c['version']=='2.16.2': break
c.pop('version_normalized',None); l=json.load(open('composer.lock')); l['packages']=[p for p in l['packages'] if p['name']!='se7enxweb/friendsofsymfony-http-cache']+[c]; l['packages'].sort(key=lambda p:p['name'])
l['stability-flags']=l.get('stability-flags') or {}; l['platform']=l.get('platform') or {}; l['platform-dev']=l.get('platform-dev') or {}
json.dump(l,open('composer.lock','w'),indent=4); d=json.load(open('composer.json')); d['require'].pop('se7enxweb/friendsofsymfony-http-cache'); json.dump(d,open('composer.json','w'),indent=4)
P
ver(){ composer show --no-ansi 2>/dev/null | grep -E 'http-cache|client-common' | sed 's/^/   /' | cut -c1-90; }
run composer install --no-scripts --no-ansi; [ $c = 0 ] && ok "existing project installed" || { no "install of the existing project"; tail -25 "$H/x"; }; ver; grep -iE 'advisor' "$H/x" | head -3
git init -q .; git config user.email t@example.com; git config user.name t; printf 'vendor/\n' > .gitignore; git add -A; git commit -qm start; echo "-- files:"; git ls-files | head -40
echo "#### what the project gets today"; run composer update friendsofsymfony/http-cache --with-dependencies --no-scripts --no-ansi; sed -n '/Problem/,$p' "$H/x" | head -8 | cut -c1-220; ver; git checkout -q -- .; composer install -q --no-scripts
echo "#### the note: the line, then the command"; python3 -I - <<'P'
import json
d=json.load(open('composer.json')); d['require']['se7enxweb/friendsofsymfony-http-cache']='~2.17.1.1'; json.dump(d,open('composer.json','w'),indent=4)
P
run composer update se7enxweb/friendsofsymfony-http-cache friendsofsymfony/http-cache --with-dependencies --no-scripts --no-ansi; [ $c = 0 ] && ok "the command of the note" || { no "the command of the note"; tail -25 "$H/x"; }
grep -E '^  - |advisor|ecipe' "$H/x" | sort -u | cut -c1-170; ver
[ -d vendor/se7enxweb/friendsofsymfony-http-cache ] && [ ! -d vendor/friendsofsymfony/http-cache ] && ok "ours in, the original out" || no "packages on disk"
echo "-- changed files of the project:"; git status --short; git diff --stat -- . ':!composer.lock' | tail -5
cat > check.php <<'P'
<?php
require 'vendor/autoload.php';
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
php -d error_reporting=8191 check.php > "$H/x" 2>&1; cat "$H/x" | head -30; [ "$(grep -c '^PASS' "$H/x")" = 6 ] && ! grep -qE 'FAIL|atal' "$H/x" && ok "classes and purge" || no "classes and purge"
echo "#### a normal composer update afterwards"; run composer update --no-scripts --no-ansi; [ $c = 0 ] && ok "composer update" || { no "composer update"; tail -20 "$H/x"; }; ver; git status --short; composer audit --locked --no-ansi 2>&1 | grep advisor | head -2
echo "RESULT $bad"; exit $bad
