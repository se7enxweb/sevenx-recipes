#!/usr/bin/env bash
# old.sh <template> <published version>: a project created with the recipe as it is now; what the changed recipe does to it
set -u; T=$1 V=$2; W=$GITHUB_WORKSPACE; cd "$W"; export COMPOSER_NO_INTERACTION=1 COMPOSER_MEMORY_LIMIT=-1; php -v | head -1; bad=0
git config --global user.name ci; git config --global user.email ci@example.com
new=https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/first-page-trial-2027-01-02/index.json
composer create-project "se7enxweb/$T:$V" project --no-progress > c.txt 2>&1; echo "create-project $T:$V: exit $?"; cd project || { tail -30 ../c.txt; exit 1; }
F="bin/console public/index.php src/Kernel.php"; for f in $F; do cmp -s $f "$W/trial/first/before/$f" && echo "$f: the recipe as it is now" || echo "$f: another version"; done
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo SEARCH_ENGINE=legacy; } > .env.local
q(){ c=0; "$@" > "$W/x.txt" 2>&1 || c=$?; echo "== $*: exit $c"; [ $c = 0 ] || { bad=1; tail -15 "$W/x.txt" | cut -c1-250; }; }
q php bin/console exponential:install --no-interaction exponential-oss; q php bin/console assets:install --symlink --relative public
case $T in *legacy*) q php bin/console ezpublish:legacy:assets_install --symlink --relative public; q php bin/console ezpublish:legacybundles:install_extensions --relative; q php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php;; esac
corepack enable; q yarn install --non-interactive --network-timeout 600000; for s in ibexa:build build; do jq -e ".scripts[\"$s\"]" package.json > /dev/null && q yarn $s; done
port=8200; pages(){ for e in prod dev; do port=$((port+1)); d=0; [ $e = dev ] && d=1; APP_ENV=$e APP_DEBUG=$d php bin/console cache:clear > "$W/cc" 2>&1 || { echo "cache:clear $e failed"; bad=1; }
  APP_ENV=$e APP_DEBUG=$d php -S 127.0.0.1:$port -t public > /dev/null 2>&1 & s=$!; sleep 2; r=; for p in / / /admin/login; do c=$(curl -s -L -o "$W/p.html" -w '%{http_code}' http://127.0.0.1:$port$p); r="$r $p $c $(stat -c %s "$W/p.html") messages $(grep -cE 'Deprecated(</b>)?:' "$W/p.html");"; done; kill $s
  echo "$1 | $e:$r"; if [ "$2" = must ]; then [[ $r =~ " "(4|5)[0-9][0-9]" " ]] && { bad=1; echo "::error::$1 $e"; }; fi; done; }
printf '/node_modules/\n/ezpublish_legacy/\n/var/\n/vendor/\n/public/\n!/public/index.php\n' >> .git-info; git init -q .; cat .git-info >> .git/info/exclude; git add -A; git add -f $F composer.json composer.lock symfony.lock; git commit -qm before; jq -c '."se7enxweb/synergy".recipe' symfony.lock
state(){ echo "   changed files: $(git status --porcelain | tr '\n' ' ' | cut -c1-300)"; echo "   the three files are $(for f in $F; do cmp -s $f "$W/trial/first/before/$f" && echo old || { cmp -s $f "$W/trial/se7enxweb/synergy/5.4/$f" && echo new || echo mixed; }; done | tr '\n' ' ')"; }
pages "before" -
echo "#### the changed recipe is out"; sed -i -E "s#https://[^\"]*se7enxweb/sevenx-recipes/[^\"]*#$new#" composer.json; echo "endpoint changed in $(grep -c first-page-trial composer.json) line(s)"; git commit -qam endpoint; composer clear-cache > /dev/null 2>&1
q composer install; state; q composer update se7enxweb/synergy; state; q composer reinstall se7enxweb/synergy; state; git add -A; git commit -qm updated --allow-empty; pages "after composer update" -
composer recipes se7enxweb/synergy 2>&1 | grep -vE '^ *$' | head -12 | cut -c1-200
echo "#### composer recipes:update, files unchanged"; for k in se7enxweb/synergy se7enxweb/exponential-platform-dxp; do echo "-- $k"; composer recipes:update $k > "$W/x.txt" 2>&1; echo "exit $?"; grep -vE '^ *$' "$W/x.txt" | head -14 | cut -c1-200; state; git add -A; git commit -qm "$k" --allow-empty; done; git diff HEAD~2 --stat | tail -8; pages "after recipes:update" must
git reset -q --hard HEAD~2; git clean -fdq
echo "#### composer recipes:update, Kernel.php with an own method"; sed -i 's/^    use MicroKernelTrait;/&\n\n    public function ownMethod(): int\n    {\n        return 1;\n    }/' src/Kernel.php; php -l src/Kernel.php; git commit -qam own; composer recipes:update se7enxweb/synergy > "$W/x.txt" 2>&1; echo "exit $?"; grep -iE 'conflict|updated|error|could not' "$W/x.txt" | head; state; cat src/Kernel.php
git reset -q --hard HEAD~1; git clean -fdq
echo "#### the three files copied by hand from the recipe"; for f in $F; do cp "$W/trial/se7enxweb/synergy/5.4/$f" $f; done; pages "files copied" must
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
