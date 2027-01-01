#!/usr/bin/env bash
# res.sh: does Composer find packages for a Platform 3.3 project? Resolution only, security check on.
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; H=$PWD; php -v | head -1; composer --version
t(){ name=$1; dir=$2; shift 2; cd "$dir"; c=0; "$@" > out.txt 2>&1 || c=$?; echo "#### $name: exit $c"
 if [ $c = 0 ]; then python3 -I -c "
import json
for p in json.load(open('composer.lock'))['packages']:
    if 'http-cache' in p['name'] or 'client-common' in p['name'] or p['name'] in('symfony/http-kernel','se7enxweb/symfony','symfony/symfony','se7enxweb/ezplatform-kernel'): print('  ',p['name'],p['version'])"; composer audit --locked --no-ansi 2>&1 | grep -E 'advisor' | head -3
 else sed -n '/Problem/,$p' out.txt | cut -c1-420 | head -24; fi; cd "$H"; }
mk(){ mkdir "$1"; python3 -I - "$1" "$2" <<'P'
import json,sys
b=json.load(open('legacy33.json')); o={'name':'example/project','type':'project','license':'proprietary','require':json.loads(sys.argv[2]),'config':b['config'],'minimum-stability':b.get('minimum-stability','stable'),'prefer-stable':True}
o['config'].pop('platform',None); open(sys.argv[1]+'/composer.json','w').write(json.dumps(o,indent=1))
P
}
composer config -g --no-plugins allow-plugins true
mk dxp '{"se7enxweb/exponential-platform-dxp":"v3.3.44.5"}'; t "package exponential-platform-dxp v3.3.44.5" dxp composer update --no-install --no-plugins --no-scripts --no-ansi
mk http '{"se7enxweb/ezplatform-kernel":"~1.3.47","se7enxweb/ezplatform-http-cache":"~2.3.19"}'; t "kernel 1.3 with http-cache 2.3" http composer update --no-install --no-plugins --no-scripts --no-ansi
mk kernel '{"se7enxweb/ezplatform-kernel":"~1.3.47"}'; t "kernel 1.3 alone" kernel composer update --no-install --no-plugins --no-scripts --no-ansi
for v in v3.3.44.24 v2.5.0.16; do mkdir "l-$v"; git clone -q --depth 1 -b $v https://github.com/se7enxweb/exponential-platform-legacy "l-$v/p" 2>/dev/null; mv "l-$v/p/composer.lock" "l-$v/lock.released" 2>/dev/null && echo "$v has a lock"; t "template exponential-platform-legacy $v" "l-$v/p" composer update --no-install --no-plugins --no-scripts --no-ansi; done
