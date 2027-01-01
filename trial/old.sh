#!/usr/bin/env bash
# old.sh <version> <branch of the current template> <few|all>: an old project with the demo, then the lines of the current template and composer update
set -u; V=$1 B=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; R=https://raw.githubusercontent.com/se7enxweb/exponential-platform-nexus
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
top(){ grep -vE '^ *$' "$1" | head -"${2:-10}" | cut -c1-260; }
console(){ for e in dev prod; do c=0; APP_ENV=$e APP_DEBUG=0 php bin/console cache:clear > "$O/cc" 2>&1 || c=$?; [ $c = 0 ] && ok "$1: cache:clear in $e" || { [ "${2-}" = soft ] && echo "$1: cache:clear in $e stops, exit $c" || no "$1: cache:clear in $e, exit $c"; top "$O/cc" 6; }; done; }
page(){ APP_ENV=prod APP_DEBUG=0 php -S 127.0.0.1:$2 -t public public/index.php > "$O/srv" 2>&1 & s=$!; sleep 3; for u in / /adminui/login; do echo "$1: $u HTTP $(curl -s -L -o "$O/page" -w '%{http_code}, %{size_download} bytes' "http://127.0.0.1:$2$u")"; done | tee "$O/p.$1"; kill $s; }
c=0; composer create-project se7enxweb/exponential-platform-nexus:$V p --no-progress --no-ansi > "$O/c" 2>&1 || c=$?; echo "create-project $V exit $c"; cd p || exit 1
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } > .env.local
[ -f bin/install-legacy-links ] && php bin/install-legacy-links > "$O/x" 2>&1
c=0; php bin/console exponential:install exponential-media --no-interaction > "$O/inst" 2>&1 || c=$?; echo "exponential:install exit $c"; [ $c = 0 ] || tail -12 "$O/inst" | cut -c1-260
c=0; { yarn install --network-timeout 600000 && yarn build:prod; } > "$O/y" 2>&1 || c=$?; echo "site theme built, exit $c"; [ $c = 0 ] || tail -8 "$O/y" | cut -c1-200
php bin/console assets:install --symlink --relative public > /dev/null 2>&1
admin(){ c=0; if [ "$V" = v1.1.0.16 ]; then yarn ez > "$O/a" 2>&1 || c=$?; else APP_ENV=prod composer ibexa-assets --no-ansi > "$O/a" 2>&1 || c=$?; fi; echo "$1: admin assets built, exit $c"; [ $c = 0 ] || { sed 's/\x1b\[[0-9;]*m//g' "$O/a" | grep -iE -A7 'ERROR in|Module not found|not found|not a function|This dependency|Cannot|resolve' | grep -vE '^ *$|^--' | awk '!x[$0]++' | head -60 | cut -c1-260; }; }
[ "$V" != v1.2.0.8 ] || { sed -i 's/^\( *\)"devDependencies": {/&\n        "webpack-sources": "^3.6.0",/' package.json; yarn install --network-timeout 600000 > /dev/null 2>&1; }
admin before
console before; page before 8090
git init -q . 2>/dev/null; git config user.email t@example.org; git config user.name t; printf '/var/\n/vendor/\n/node_modules/\n/public/\n/ezpublish_legacy/\n/.env.local\n' >> .git/info/exclude; git add . > /dev/null 2>&1; git commit -qm before
echo "=== composer update without a change"; c=0; composer update --dry-run --no-scripts --no-progress --no-ansi > "$O/u0" 2>&1 || c=$?; echo "exit $c"; [ $c = 2 ] && ok "refused, as reported" || no "exit $c, expected 2"
echo "=== lines taken ($W)"; curl -fsS -o ../composer.new.json $R/$B/composer.json; python3 "$H/lines.py" ../composer.new.json $W; composer validate --no-check-publish --no-check-lock --no-ansi | head -5; git commit -qam lines
echo "=== composer update --no-scripts"; c=0; composer update --no-scripts --no-progress --no-ansi > "$O/u" 2>&1 || c=$?; echo "exit $c"; grep -E 'Lock file operations|advisor|Configuring|Unconfiguring' "$O/u" | cut -c1-160; grep -E '^  - Upgrading .*(twig \(|dxp-core|site-legacy|exponential \()' "$O/u" | sort -u
[ $c = 0 ] && ok "composer update" || { no "composer update"; grep -vE '^ *$|^  - (Down|Inst|Lock|Upg)' "$O/u" | tail -25 | cut -c1-330; exit 1; }
composer audit --abandoned=ignore --no-ansi && ok audit || no audit
composer show 2>/dev/null | grep -E "admin-ui-assets|platform-dxp |/oss "; git status --porcelain --untracked-files=all | sed 's/^/   /' | head -70
console "after the update" soft
echo "=== own files back"; git checkout HEAD -- $(for f in .env .env.dev .gitignore config src; do [ ! -e $f ] || git ls-files --error-unmatch $f > /dev/null 2>&1 && echo $f; done)
new='assets config public/favicon.ico public/favicon.png src templates translations :!config/packages/synergy.yaml'; to=../added/x; git ls-files --others --exclude-standard -- $new | sed 's/^/   new: /' | head -40
git ls-files -z --others --exclude-standard -- $new | while IFS= read -r -d '' f; do mkdir -p "$to/$(dirname "$f")" && mv "$f" "$to/$f"; done
for e in dev prod; do mv var/cache/$e var/cache/$e.before-update; done
if [ "$V" = v1.2.0.8 ]; then console "before the two files of v1.2.0.9" soft
 f=src/DependencyInjection/CompilerPass/ExponentialMediaInstallerArgumentsPass.php; curl -fsS -o $f $R/v1.2.0.9/$f; python3 - <<'Y'
s=open('src/Kernel.php').read().split('\n'); i=[k for k,l in enumerate(s) if 'ExponentialInstallerTagPass' in l and 'addCompilerPass' in l][-1]; s.insert(i+1,'        $container->addCompilerPass(new CompilerPass\\ExponentialMediaInstallerArgumentsPass());'); open('src/Kernel.php','w').write('\n'.join(s))
Y
fi
console after
c=0; composer install --no-progress --no-ansi > "$O/i" 2>&1 || c=$?; [ $c = 0 ] && ok "composer install with its scripts" || { no "composer install, exit $c"; tail -12 "$O/i" | cut -c1-250; }
yarn install --network-timeout 600000 > "$O/y" 2>&1 && yarn build:prod > "$O/y" 2>&1 && ok "site theme builds after the update" || { no "site theme"; tail -6 "$O/y"; }; admin after
if [ $c != 0 ]; then no "admin assets after"; echo "--- files of the configuration for the assets:"; ls -l --time-style=full-iso var/encore | cut -c30-200; ls -d vendor/ibexa/* 2>/dev/null; grep -rhoE "vendor/ibexa/[a-z-]+" var/encore 2>/dev/null | sort | uniq -c; grep -n ibexa webpack.config.js ibexa.webpack.config.js ibexa.webpack.custom.config.js 2>/dev/null | head -30
 mv var/encore var/encore.before-update; php bin/console cache:clear > /dev/null 2>&1; APP_ENV=prod composer install --no-progress --no-ansi > /dev/null 2>&1; admin "after, with var/encore moved away"; [ $c != 0 ] || ok "cured by moving var/encore"; fi
page after 8091; grep -q 'login HTTP 200' "$O/p.after" && ok "the sign-in page of the administration opens" || { no "sign-in page"; grep -h CRITICAL var/log/prod.log | tail -2 | cut -c1-400; };  diff <(sed 's/^before//;s/,.*//' "$O/p.before") <(sed 's/^after//;s/,.*//' "$O/p.after") && ok "the pages answer as before" || no pages
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
