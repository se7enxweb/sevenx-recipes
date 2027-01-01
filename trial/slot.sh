#!/usr/bin/env bash
# slot.sh <slot> <dxp version> <skeleton folder> [folder of dxp, used under the number 1.3.0.0]: a new project that takes this recipe of master
set -u; S=$1 V=$2 T=$3 L=${4-}; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
export TPL=$(cat $T/.env $T/.env.dev 2>/dev/null | grep -E '^APP_SECRET=.' | tail -1 | cut -d= -f2- | tr -d "\"'")
python3 - "$V" "$L" $T/composer.json "$H/leg-${5-5.x}.json" <<'Y'
import json,sys
v,l,f=sys.argv[1:4]; d=json.load(open(f)); d['require']['se7enxweb/exponential-platform-dxp']=v
if l: d.setdefault('repositories',[]); d['repositories'].append({'type':'path','url':l,'options':{'symlink':False,'versions':{'se7enxweb/exponential-platform-dxp':'1.3.0.0'}}})
d['minimum-stability']='dev'; d['prefer-stable']=True
if v.startswith('1.'):  # these versions bring Exponential 6: the settings of the Legacy template of the same line
    g=json.load(open(sys.argv[4])); d['extra'].update({k:x for k,x in g['extra'].items() if 'legacy' in k}); d['config'].setdefault('allow-plugins',{}).update(g['config'].get('allow-plugins',{})); print('from the Legacy template:',[k for k in g['extra'] if 'legacy' in k])
json.dump(d,open(f,'w'),indent=4); print('requires',{k:x for k,x in d['require'].items() if 'dxp' in k or 'synergy' in k}, d['extra']['symfony']['endpoint'])
Y
N=$(python3 -c "import json;print(json.load(open('$T/composer.json'))['name'])"); rm -rf $T/.git; cd "$RUNNER_TEMP"; c=0
composer create-project "$N" p 99.0.0 --repository="{\"type\":\"path\",\"url\":\"$T\",\"options\":{\"symlink\":false,\"versions\":{\"$N\":\"99.0.0\"}}}" -n --no-progress --no-ansi > c.log 2>&1 || c=$?
echo "create-project exit $c, recipes run: $(grep -c Configuring c.log)"; grep -E 'Configuring se7enxweb/' c.log | cut -c1-150; [ $c = 0 ] && ok create-project || { no create-project; grep -vE '^ *$|^  - (Down|Inst|Lock)' c.log | tail -25 | cut -c1-280; }
[ -f p/vendor/autoload.php ] || exit 1; cd p; composer show se7enxweb/exponential-platform-dxp | grep ^versions; composer show se7enxweb/synergy 2>/dev/null | grep ^versions
python3 - "$S" <<'Y' && ok "the recipe of slot $S was taken" || no "another recipe than $S"
import json,sys
d=json.load(open('symfony.lock')); x=d.get('se7enxweb/exponential-platform-dxp',{}); r=x.get('recipe',{}); print('recipe',r.get('version'),r.get('ref','')[:10],r.get('repo'),r.get('branch')); print('synergy recipe',d.get('se7enxweb/synergy',{}).get('recipe',{}).get('version')); sys.exit(r.get('version') not in ((sys.argv[1],'4.6.x-dev') if sys.argv[1]=='4.6' else (sys.argv[1],)))
Y
echo "files of the recipe missing in the project: $(python3 -c "
import json,os;d=json.load(open('symfony.lock'))['se7enxweb/exponential-platform-dxp'];print([f for f in d.get('files',[]) if not os.path.exists(f)])")"
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"' > .env.local
echo "prod without a secret of its own: list $(APP_ENV=prod APP_DEBUG=0 php bin/console list --raw > ../l0 2>&1; echo $?), secret: $(APP_ENV=prod php "$H/secret.php")"; grep -hiE 'secret' ../l0 | head -2 | cut -c1-200; echo "APP_SECRET=$(php -r 'echo bin2hex(random_bytes(16));')" > .env.prod.local
for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; c=0; php bin/console cache:clear > ../cc 2>&1 || c=$?; l=0; php bin/console list --raw > ../ll 2>&1 || l=$?; n=$(php "$H/names.php" 2>/dev/null | tr '\n' ' '); s=$(php "$H/secret.php"); echo "$e: cache:clear $c, list $l, without a value: $n; secret: $s"; [ "$c$l" = 00 ] && ok "$e starts" || { no "$e"; grep -vE '^ *$' ../cc | head -6 | cut -c1-260; }; [ "$s" = generated ] && ok "$e: own generated secret" || no "$e: secret $s"; done
export APP_ENV=dev; i=$(grep -oE '^(exponential|ibexa):install' ../ll | head -1); c=0; php bin/console ${i:-ibexa:install} exponential-oss -n > ../inst 2>&1 || c=$?; echo "${i:-ibexa:install} exponential-oss exit $c"; [ $c = 0 ] && ok "database installed" || { no "database"; grep -vE '^ *$' ../inst | tail -6 | cut -c1-260; }
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
