#!/usr/bin/env bash
# lock.sh: the lock of a template with the newest kernel and the corrected rich text package
set -u; bad=0; cd src; O=$RUNNER_TEMP; mkdir -p ../out
composer config -g github-oauth.github.com "$GH"
composer install --no-scripts --no-progress --no-ansi > "$O/i" 2>&1 || { tail -30 "$O/i"; exit 1; }
git add -A -- composer.json composer.lock symfony.lock
composer update se7enxweb/exponential se7enxweb/fieldtype-richtext --minimal-changes --no-scripts --no-progress --no-ansi > "$O/u" 2>&1 || { tail -30 "$O/u"; exit 1; }
grep -E '^  - (Upgr|Down|Inst|Remov)|advisor' "$O/u" | sort -u | cut -c1-170
K=$(find ezpublish_legacy vendor/se7enxweb/exponential -path '*kernel/classes/ezpersistentobject.php' 2>/dev/null | head -1); echo "$K"
[ "$(grep -c 'function translatedColumns' "$K")" = 1 ] && echo "PASS the kernel has the correction" || { echo "::error::FAIL the kernel has no correction"; bad=1; }
for p in exponential fieldtype-richtext; do composer show --locked se7enxweb/$p | grep -E "^(versions|source)"; done
composer validate --no-check-publish || bad=1; composer audit --locked --no-ansi || bad=1
git diff --stat; git diff --binary -- composer.json composer.lock symfony.lock > ../out/lock.diff; exit $bad
