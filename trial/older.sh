#!/usr/bin/env bash
# trial/older.sh <folder with the checkout of a release> <note|repair|noplugins>
set -u; T=$1; K=$2; W=$RUNNER_TEMP/w; d=$W/p; mkdir -p $d; bad=0; C=se7enxweb/exponential-platform-dxp-core; U=se7enxweb/user
c(){ composer "$@" -n --no-progress --no-ansi; }
fail(){ echo "::error::$1"; bad=1; }
git -C $T archive HEAD | tar xf - -C $d; cd $d; git config --global user.name test; git config --global user.email test@example.invalid; git config --global init.defaultBranch main
SE=$(sed -n 's/^SEARCH_ENGINE=//p' .env | tail -1 | tr -d "\"'"); find . \( -type f -o -type l \) | sort > $W/tracked
python3 -I - $K <<'P'
import json,re,sys
j=json.load(open('composer.json'))
if sys.argv[1]!='site':
    j['scripts']['auto-scripts']={}
    for e in('post-install-cmd','post-update-cmd'): j['scripts'][e]=[]
    open('composer.json','w').write(json.dumps(j,indent=4,ensure_ascii=False)+'\n')
t=open('.env').read()
for k,x in(('APP_ENV','prod'),('MAILER_DSN','smtp://own.example.invalid'),('HTTPCACHE_DEFAULT_TTL','4321'),('CACHE_NAMESPACE','testspace')):
    t,n=re.subn(r'(?m)^%s=.*$'%k,'%s=%s'%(k,x),t)
    if not n: t=t.rstrip('\n')+'\n%s=%s\n'%(k,x)
open('.env','w').write(t)
P
own="prod smtp://own.example.invalid 4321 testspace"
cat > $W/eff.php <<'P'
<?php require 'vendor/autoload.php'; $a=(new Symfony\Component\Dotenv\Dotenv())->parse(file_get_contents('.env')); echo implode(' ',array_map(fn($k)=>$a[$k]??'-',['APP_ENV','MAILER_DSN','HTTPCACHE_DEFAULT_TTL','CACHE_NAMESPACE']));
P
eff(){ e=$(php $W/eff.php); echo "  effective: $e"; [ "${1:-}" != own ] || [ "$e" = "$own" ] || fail "own values do not count"; }
con(){ APP_ENV=prod SEARCH_ENGINE=$SE php bin/console cache:clear --no-warmup --no-debug > $W/cc 2>&1; r1=$?; APP_ENV=prod SEARCH_ENGINE=$SE php bin/console list --raw --no-debug > $W/list 2>&1; r2=$?; echo "cache:clear exit $r1, console list exit $r2, $(wc -l < $W/list) lines, ibexa migrations: $(grep -c ibexa:doctrine:migrations $W/list)"; [ $r1$r2 = 00 ] || { grep -m3 -vE '^\s*$' $W/cc | cut -c1-250; [ "${1:-}" = maybe ] || fail "the console stops"; }; }
st(){ echo "git status:"; git status --short | sed 's/^/  /' | head -${1:-40}; echo "  ($(git status --short | wc -l) lines)"; }
rec(){ echo "exit $2; recipes configured: $(grep -c Configuring $1)"; grep -E '^ +- (Upgrading|Installing|Removing)' $1 | grep -v Extracting | sort -u | head -12 | cut -c1-140; }
blocks(){ grep -nE '###[<>] se7enxweb/(exponential-platform-dxp|synergy) ###' .env; }
c install $([ $K = site ] && echo --no-scripts) > $W/i.log 2>&1; r=$?; echo "install exit $r"; [ $r = 0 ] || { tail -15 $W/i.log | cut -c1-250; exit 5; }
git init -q .; git add --force --pathspec-from-file=$W/tracked; git commit -q -m before; echo "files in the commit: $(git ls-files | wc -l)"; st 12; eff own; [ $K = site ] || con maybe
case $K in
note) echo "== step 1"; c update $C $U --no-scripts > $W/u.log 2>&1; r=$?; rec $W/u.log $r; [ $r = 0 ] || fail update; blocks; eff
 echo "== step 2"; git checkout HEAD -- .env config/bundles.php || fail checkout; eff own; [ -z "$(blocks)" ] || fail "block still there"
 echo "== step 3 (step 4 of the guide)"; new='assets config public/favicon.ico public/favicon.png src templates translations :!config/packages/synergy.yaml'
 git ls-files --others --exclude-standard -- $new; to=../added-by-the-update/$(date +%Y%m%d-%H%M%S)
 git ls-files -z --others --exclude-standard -- $new | while IFS= read -r -d '' f; do mkdir -p "$to/$(dirname "$f")" && mv "$f" "$to/$f"; done; st
 echo "== step 4"; c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; [ $r = 0 ] || fail install; grep -q Configuring $W/i2.log && fail "Flex repeats"; con; st; eff own
 git add composer.lock symfony.lock; git commit -q -m "Updated packages"; echo "commit exit $?"; [ -z "$(git status --short)" ] || fail "something is left over"
 echo "== a later update"; c update se7enxweb/doctrine-schema > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; grep -q Configuring $W/u2.log && fail "Flex repeats at a later update"; eff own; st;;
repair) echo "== updated without the steps"; PASS=src/DependencyInjection/CompilerPass/ExponentialMediaInstallerArgumentsPass.php; old=; [ -f $PASS ] || old=1
 if [ -n "$old" ]; then echo "== step 1 of the guide: the requirements of the new version"; curl -sSf -o $W/new.json https://raw.githubusercontent.com/se7enxweb/exponential-platform-nexus/1.2.0.x/composer.json; python3 -I - $W/new.json <<'P'
import json,sys
j=json.load(open('composer.json')); n=json.load(open(sys.argv[1]))
for k in('require','require-dev','conflict','replace','provide','config','repositories','minimum-stability','prefer-stable'):
    if j.get(k)!=n.get(k): print('  taken over:',k); j.pop(k,None)
    if k in n: j[k]=n[k]
open('composer.json','w').write(json.dumps(j,indent=4,ensure_ascii=False)+'\n')
P
 git commit -q -m "composer.json of the new version" composer.json; fi
 c update $([ -n "$old" ] || echo $C $U) --no-scripts > $W/u.log 2>&1; r=$?; rec $W/u.log $r; [ $r = 0 ] || { grep -m5 -iE 'advisor|problem|conflict' $W/u.log | cut -c1-250; fail update; }; eff
 echo "== the search of the text"; blocks; n=$(blocks | wc -l); echo "blocks: $((n/2))"; [ $n -ge 2 ] || fail "no block found"; [ -z "$old" ] || [ $n = 4 ] || fail "not both blocks"
 for p in exponential-platform-dxp synergy; do sed -i "\\,^###> se7enxweb/$p ###,,\\,^###< se7enxweb/$p ###,d" .env; done; [ -z "$(blocks)" ] || fail "block still there"
 eff own; echo "left of Flex in .env: $(git diff -- .env | grep -cE '^[+-]($|[^+-])') lines"; git diff -- .env | grep -E '^[+-]' | sed -E 's/=.*/=/'
 N=$(git rev-parse HEAD); if [ -n "$old" ]; then git add -A; git commit -q -m "The update, committed as it was"; fi
 echo "== the other changes: git diff <number> -- .gitignore config src"; git diff $N --stat -- .gitignore config src | tail -30; git diff $N -- config/bundles.php | grep -c '^-  '; git checkout $N -- .gitignore config src || fail checkout; cmp config/bundles.php <(git show $N:config/bundles.php) || fail "bundles.php is not back"
 echo "== step 4"; new='assets config public/favicon.ico public/favicon.png src templates translations :!config/packages/synergy.yaml'; to=../added-by-the-update/$(date +%Y%m%d-%H%M%S)
 l(){ if [ -n "$old" ]; then git diff -z --name-only --diff-filter=A $N -- $new; else git ls-files -z --others --exclude-standard -- $new; fi; }; l | tr '\0' '\n'
 l | while IFS= read -r -d '' f; do mkdir -p "$to/$(dirname "$f")" && mv "$f" "$to/$f"; done
 if [ -n "$old" ]; then curl -sSf -o $PASS --create-dirs https://raw.githubusercontent.com/se7enxweb/exponential-platform-nexus/v1.2.0.9/$PASS; sed -i '/ExponentialInstallerTagPass/a\        $container->addCompilerPass(new CompilerPass\\ExponentialMediaInstallerArgumentsPass());' src/Kernel.php; git diff $N -- src/Kernel.php | grep '^[+-]'; php -l src/Kernel.php; fi
 echo "== step 5 without the front end"; mv var/cache/prod var/cache/prod.before-update; con; c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; [ $r = 0 ] || fail install; grep -q Configuring $W/i2.log && fail "Flex repeats"; con
 echo "against the commit from before the update:"; git add -A; git diff --cached --stat $N | tail -30
 grep -q '^ibexa:doctrine:migrations' $W/list && fail "the migrations commands are still there"
 echo "== a later update"; c update se7enxweb/doctrine-schema se7enxweb/admin-ui > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; blocks && fail "the blocks came back"; eff own;;
noplugins) c update $C $U --no-plugins > $W/u.log 2>&1; r=$?; rec $W/u.log $r; eff own; st; for x in vendor/autoload_runtime.php; do [ -e $x ] && echo "there: $x" || echo "MISSING: $x"; done; con maybe
 echo "== then a normal composer install"; c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; eff; st; con maybe
 echo "== then a normal update of another package"; c update se7enxweb/doctrine-schema > $W/u2.log 2>&1; r=$?; rec $W/u2.log $r; blocks; eff; st;;
site) # a real site in production: demo content, built front end, built production container, pages; the scripts of the project run
 x(){ "$@" > $W/x.log 2>&1; r=$?; echo "$*: exit $r"; [ $r = 0 ] || { tail -12 $W/x.log | cut -c1-300; [ -n "${soft:-}" ] || { echo "STOP before the update"; exit 7; }; }; }
 { echo APP_ENV=prod; echo APP_DEBUG=0; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo SEARCH_ENGINE=legacy; } > .env.local
 for k in "assets:install --symlink --relative public" "ezpublish:legacy:assets_install --symlink --relative --force public" "ezpublish:legacybundles:install_extensions --relative" "ngsite:symlink:project" "ngsite:symlink:legacy" "ezpublish:legacy:script bin/php/ezpgenerateautoloads.php" "exponential:install exponential-media --no-interaction" "lexik:jwt:generate-keypair --skip-if-exists" "ibexa:graphql:generate-schema"; do x php bin/console $k; done
 corepack enable || true; x yarn install --non-interactive --network-timeout 600000; x yarn build:prod; x composer run-script ibexa-assets
 x php bin/console cache:clear --env=prod
 pages(){ (exec php -S 127.0.0.1:8000 -t public $GITHUB_WORKSPACE/gh-workflows/actions/exponential-browser-tests/router.php > $W/web.log 2>&1) & w=$!; sleep 4
  for u in / /adminui/login /legacy_admin/user/login; do h=$(curl -s -L -m 120 -o $W/page -w '%{http_code}' http://127.0.0.1:8000$u); echo "  production $u: HTTP $h"; [ "$h" = 200 ] || { head -c 400 $W/page; fail "$1: $u answers $h"; }; done; kill $w; wait $w 2>/dev/null; }
 about(){ php bin/console about 2>&1 | grep -E 'Environment|Debug' | tr '\n' ' '; echo; }
 pages before; about; ls -d var/cache/*; ls var/cache/prod | grep -i container; git add -A; git commit -q -m "The site before the update"
 echo "== step 1"; c update $C $U --no-scripts > $W/u.log 2>&1; r=$?; rec $W/u.log $r; [ $r = 0 ] || fail update; blocks
 echo "== step 2"; git checkout HEAD -- .env config/bundles.php || fail checkout; eff own
 echo "== step 3 (step 4 of the guide)"; new='assets config public/favicon.ico public/favicon.png src templates translations :!config/packages/synergy.yaml'; to=../added-by-the-update/$(date +%Y%m%d-%H%M%S)
 git ls-files -z --others --exclude-standard -- $new | while IFS= read -r -d '' f; do mkdir -p "$to/$(dirname "$f")" && mv "$f" "$to/$f"; done
 echo "== step 4 with the production container from before the update"; ls var/cache/prod | grep -i container
 c install > $W/i2.log 2>&1; r=$?; rec $W/i2.log $r; grep -E 'Executing script|\[(OK|KO)\]' $W/i2.log; grep -m5 -iE 'error|exception|fatal' $W/i2.log | cut -c1-300
 if [ $r != 0 ]; then echo "::warning::step 4 fails with the old container"; echo "== the same with the old cache set aside"; mv var/cache/prod var/cache/prod.old; c install > $W/i3.log 2>&1; r=$?; rec $W/i3.log $r; grep -E '\[(OK|KO)\]' $W/i3.log; [ $r = 0 ] || { tail -15 $W/i3.log | cut -c1-300; fail "step 4 fails also without the old cache"; }; fi
 php bin/console cache:clear > $W/cc 2>&1; r=$?; echo "cache:clear exit $r"; [ $r = 0 ] || fail "cache:clear"
 about; pages after; st; eff own;;
esac
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
