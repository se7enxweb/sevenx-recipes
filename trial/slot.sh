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
    g=json.load(open(sys.argv[4])); d['extra'].update({k:x for k,x in g['extra'].items() if 'legacy' in k}); d['config']['allow-plugins']=g['config']['allow-plugins']; print('from the Legacy template:',[k for k in g['extra'] if 'legacy' in k])
if v.startswith('5.0'): d['extra']['symfony']['endpoint']=[x.replace('/sevenx-recipes/master/index.json','/sevenx-recipes/other-templates-trial/index-trial.json') for x in d['extra']['symfony']['endpoint']]
if v.startswith('1.5'): d['require']['se7enxweb/site-bundle']='6.x-dev'
if v.startswith('1.4'): d['require']['se7enxweb/site-bundle']='5.0.x-dev'; d['require']['se7enxweb/site-legacy-bundle']='^5.0'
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
echo "prod without a secret of its own: list $(APP_ENV=prod APP_DEBUG=0 php bin/console list --raw > ../l0 2>&1; echo $?), secret: $(APP_ENV=prod php "$H/secret.php")"; grep -hiE 'secret' ../l0 | head -2 | cut -c1-200; git init -q .; git check-ignore -q .env.local && ok ".env.local is ignored by Git in the new project" || no ".env.local is not ignored"; grep -n 'env.local' .gitignore
php -r 'echo PHP_EOL, "APP_SECRET=", bin2hex(random_bytes(16)), PHP_EOL;' >> .env.local; php bin/console cache:clear --env=prod > ../g 2>&1 && ok "the commands of the guide" || { no "the commands of the guide"; tail -5 ../g; }; echo "lines in .env.local: $(sed -E 's/=.*/=.../' .env.local | grep . | tr '\n' ' ')"
for e in dev prod; do export APP_ENV=$e APP_DEBUG=0; c=0; php bin/console cache:clear > ../cc 2>&1 || c=$?; l=0; php bin/console list --raw > ../ll 2>&1 || l=$?; n=$(php "$H/names.php" 2>/dev/null | tr '\n' ' '); s=$(php "$H/secret.php"); echo "$e: cache:clear $c, list $l, without a value: $n; secret: $s"; [ "$c$l" = 00 ] && ok "$e starts" || { no "$e"; grep -vE '^ *$' ../cc | head -6 | cut -c1-260; }; [ "$s" = generated ] && ok "$e: own generated secret" || no "$e: secret $s"; done
export APP_ENV=dev; i=$(grep -oE '^(exponential|ibexa):install' ../ll | head -1); c=0; php bin/console ${i:-ibexa:install} exponential-oss -n > ../inst 2>&1 || c=$?; echo "${i:-ibexa:install} exponential-oss exit $c"; [ $c = 0 ] && ok "database installed" || { no "database"; grep -vE '^ *$' ../inst | tail -6 | cut -c1-260; }
composer show se7enxweb/site-bundle 2>/dev/null | grep -E '^(versions|source)'; echo "icon set: $(grep -n 'icon_set:' config/packages/ibexa.yaml)"; export APP_ENV=dev APP_DEBUG=1; unset APP_DEBUG; php "$H/user.php" "$O/who"
[ -x node_modules/.bin/encore ] || yarn install --non-interactive --network-timeout 600000 > "$O/y" 2>&1 || { no "yarn install"; tail -5 "$O/y"; }; [ -e node_modules/.bin/ibexa-generate-tsconfig ] && yarn ibexa-generate-tsconfig --use-relative-paths > "$O/y" 2>&1; php bin/console assets:install --symlink --relative public > /dev/null 2>&1; yarn ibexa:build > "$O/y" 2>&1 && ok "the administration builds" || { no "build"; composer show 2>/dev/null | grep -E 'se7enxweb/(admin-ui|exponential-platform-dxp|fieldtype-richtext)' | cut -c1-110; sed 's/\x1b\[[0-9;]*m//g' "$O/y" | sed -n '/These dependencies were not found/,/^error/p' | grep -vE 'Progress|^ *$' | head -60 | cut -c1-260; }
PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:8101 -t "$PWD/public" "$H/router.php" > "$O/srv" 2>&1 & q=$!; sleep 3; mkdir -p "$O/pic.$S"; TAGS=$([ $S = 1.4 ] && echo need) NODE_PATH=$RUNNER_TEMP/pw/node_modules node "$H/icons.js" http://127.0.0.1:8101 "$O/who" "$O/pic.$S" && ok "pages open" || { no "pages"; tail -5 "$O/srv"; grep -hE "CRITICAL|ERROR" var/log/*.log | tail -3 | cut -c1-400; }; kill $q
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
