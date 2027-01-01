#!/usr/bin/env bash
# files.sh <version> <own|complete>: which files of a project, changed by its owner, the update command changes
set -uo pipefail
export COMPOSER_NO_AUDIT=0 COMPOSER_NO_INTERACTION=1
composer create-project --no-scripts --no-progress "se7enxweb/exponential-platform-nexus:$1" site > create.txt 2>&1 || { tail -20 create.txt; exit 1; }
cd site
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_dev.db"' >> .env.local
echo "APP_SECRET=$(openssl rand -hex 16)" >> .env.local
# the owner's own changes: a comment at the end of every settings file, and one bundle only for two environments
n=0
while read -r f; do printf '\n# change of the owner\n' >> "$f"; n=$((n+1)); done < <(find .env config -type f \( -name '*.yaml' -o -name '*.yml' -o -name .env \); ls public/.htaccess .gitignore 2>/dev/null)
echo "OWNER changed $n files"
printf '\n// change of the owner\n' >> public/index.php
sed -i '0,/\[.all. => true\]/s//["all" => true, "test" => false]/' config/bundles.php
git init -q .; git add -A 2>/dev/null; git -c user.name=t -c user.email=t@example.com commit -qm start
[ "$2" = complete ] && \cp -f ../trial/update/symfony.lock-21 symfony.lock
\cp symfony.lock ../symfony.lock.before
composer config --global repositories.coming "$(cat ../trial/update/package.json)"
composer update se7enxweb/ibexa-site-api --no-progress > ../update.txt 2>&1; echo "UPDATE exit status $?"
grep -E 'Symfony operations|Locking|Upgrading .*=>|Configuring|Skipping|IGNORING|ERROR' ../update.txt | sort | uniq -c | head -60
cmp -s symfony.lock ../symfony.lock.before && echo "SYMFONYLOCK unchanged by the update" || echo "SYMFONYLOCK changed by the update"
git status --porcelain -uall > ../status.txt
echo "OTHER files: $(grep -cE ' "?(ezpublish_legacy|src/ezpublish_legacy|vendor|var)/' ../status.txt)"
grep -vE ' "?(ezpublish_legacy|src/ezpublish_legacy|vendor|var)/' ../status.txt | sed 's/^/FILE /' | head -150
echo "OWNER changes lost: $(git diff | grep -cE '^-.*change of the owner')"
git diff > ../full.diff
git diff -- . ':!composer.lock' ':!symfony.lock' ':!ezpublish_legacy' ':!src/ezpublish_legacy' | sed 's/^/DIFF /' | head -400
# the same command once more: what is left
git add -A 2>/dev/null; git -c user.name=t -c user.email=t@example.com commit -qm second
composer update se7enxweb/ibexa-site-api --no-progress > ../update2.txt 2>&1; echo "SECOND run: exit status $?, $(git status --porcelain | wc -l) files changed"
php bin/console about > ../about.txt 2>&1 && echo "CONSOLE starts" || { echo "CONSOLE does not start"; tail -8 ../about.txt; }
exit 0
