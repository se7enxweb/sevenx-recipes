#!/usr/bin/env bash
# res.sh: does Composer find packages for a Platform 3.3 project? Resolution only, security check on.
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; H=$PWD; php -v | head -1; composer --version
t(){ name=$1; dir=$2; shift 2; cd "$dir"; c=0; "$@" > out.txt 2>&1 || c=$?; echo "#### $name: exit $c"
 if [ $c = 0 ]; then python3 -I -c "
import json
for p in (lambda d:d['packages']+d['packages-dev'])(json.load(open('composer.lock'))):
    if 'http-cache' in p['name'] or 'client-common' in p['name'] or p['name'] in('symfony/http-kernel','se7enxweb/symfony','symfony/symfony','se7enxweb/ezplatform-kernel'): print('  ',p['name'],p['version'])"; composer audit --locked --no-ansi 2>&1 | grep -E 'advisor' | head -3
 else sed -n '/Problem/,$p' out.txt | cut -c1-420 | head -24; fi; cd "$H"; }
mk(){ mkdir "$1"; python3 -I - "$1" "$2" <<'P'
import json,sys
b=json.load(open('legacy33.json')); o={'name':'example/project','type':'project','license':'proprietary','require':json.loads(sys.argv[2]),'config':b['config'],'minimum-stability':b.get('minimum-stability','stable'),'prefer-stable':True}
o['config'].pop('platform',None); open(sys.argv[1]+'/composer.json','w').write(json.dumps(o,indent=1))
P
}
composer config -g --no-plugins allow-plugins true
git clone -q https://github.com/se7enxweb/FOSHttpCache "$H/fos" && git -C "$H/fos" checkout -q fd83b32e9961a153d054c0f94c80ebff8bdbd3e7 && git -C "$H/fos" log --oneline -1
own(){ python3 -I - "$1" "$H/fos" <<'P'
import json,sys
p=sys.argv[1]+'/composer.json'; d=json.load(open(p)); d['repositories']=[{'type':'path','url':sys.argv[2],'options':{'symlink':False,'versions':{'se7enxweb/friendsofsymfony-http-cache':'2.17.1.1'}}}]
if sys.argv[1].endswith('named'): d['require']['se7enxweb/friendsofsymfony-http-cache']='~2.17.1.1'
open(p,'w').write(json.dumps(d,indent=1))
P
}
U="composer update --no-install --no-plugins --no-scripts --no-ansi"
for w in known named; do
mk k-$w '{"se7enxweb/ezplatform-kernel":"~1.3.47"}'; own k-$w; t "kernel 1.3, our package $w" k-$w $U
mk h-$w '{"se7enxweb/ezplatform-kernel":"~1.3.47","se7enxweb/ezplatform-http-cache":"~2.3.19"}'; own h-$w; t "kernel 1.3 and http-cache 2.3, our package $w" h-$w $U
done
git clone -q --depth 1 -b client-common-corrected-2.6 https://github.com/se7enxweb/ezplatform-search-extra x-named
python3 -I - "$H/fos" <<'P'
import json,sys
p='x-named/composer.json'; d=json.load(open(p)); d['repositories']=[{'type':'path','url':sys.argv[1],'options':{'symlink':False,'versions':{'se7enxweb/friendsofsymfony-http-cache':'2.17.1.1'}}}]
d['require-dev']['se7enxweb/friendsofsymfony-http-cache']='~2.17.1.1'; open(p,'w').write(json.dumps(d,indent=1))
P
t "ezplatform-search-extra 2.6, our package named for the tests" x-named $U
