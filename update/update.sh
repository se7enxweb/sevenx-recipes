#!/usr/bin/env bash
# update.sh: the one update command in an existing project, with the coming release offered as a package
set -uo pipefail
composer config --global repositories.coming "$(cat "$GITHUB_WORKSPACE/trial/update/package.json")"
composer --version
list() { php "$GITHUB_WORKSPACE/trial/update/list.php" composer.lock; }
list > "$RUNNER_TEMP/lock-before"; cp composer.json "$RUNNER_TEMP/composer.json.before"
env | grep -E '^COMPOSER_NO_(AUDIT|SECURITY)|^COMPOSER_AUDIT' || true
composer update se7enxweb/ibexa-site-api 2>&1 | tee "$RUNNER_TEMP/update.txt"
echo "UPDATE exit status ${PIPESTATUS[0]}"
list > "$RUNNER_TEMP/lock-after"
echo "CHANGED packages in the lock:"; diff "$RUNNER_TEMP/lock-before" "$RUNNER_TEMP/lock-after"
cmp composer.json "$RUNNER_TEMP/composer.json.before" && echo "CHANGED composer.json: no"
echo "ADVISORIES $(grep -iE 'security vulnerability|advisories' "$RUNNER_TEMP/update.txt" | head -n 3)"
grep -rn 'ng_content:embedAction\|ibexa_content:embedAction' vendor/se7enxweb/ibexa-site-api/bundle | head -n 3
grep -q '^se7enxweb/ibexa-site-api 7.0.4.2$' "$RUNNER_TEMP/lock-after"
