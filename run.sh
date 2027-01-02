#!/usr/bin/env bash
# one line of the editor change: format and lint of the scripts, and the corrected integration test
set -u; B=$1; W=$GITHUB_WORKSPACE; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
cd "$W/r"; D=ibexa_richtext; [ "$B" = 4.6 ] && D=ezrichtext
T=tests/integration/Repository/RichTextFieldTypeIntegrationTest.php
export COMPOSER_ROOT_VERSION="$(jq -r '.extra["branch-alias"] | to_entries[0].value // empty' composer.json)"; echo "root version $COMPOSER_ROOT_VERSION"
[ ! -e .github/use-platform-packages.sh ] || bash .github/use-platform-packages.sh > /dev/null
composer update --no-progress --no-interaction --no-ansi > "$RUNNER_TEMP/c" 2>&1 && ok 'composer update' || { no 'composer update'; tail -25 "$RUNNER_TEMP/c"; }
it(){ vendor/bin/phpunit -c phpunit-integration-legacy.xml --filter "$1" > "$RUNNER_TEMP/p" 2>&1; e=$?; tail -28 "$RUNNER_TEMP/p" | cut -c1-300; return $e; }
echo '== the integration test as it is now'; it testCreateContentWithInvalidCustomTag && no 'the old test should be red' || { [ "$(grep -cE "^[0-9]+\) .*testCreateContentWithInvalidCustomTag" "$RUNNER_TEMP/p")" = 2 ] && ok 'two cases of the old test are red' || no 'other faults than the two cases'; }
git mv tests/integration/Repository/_fixtures/$D/custom_tags/invalid/video.xml tests/integration/Repository/_fixtures/$D/custom_tags/valid/value_without_definition.xml
(cd "$W/trial/new/$B" && find . -type f) | while read -r f; do cat "$W/trial/new/$B/$f" > "$f"; done; git add tests
echo '== the corrected integration test'; it 'CustomTag' && ok 'the corrected test' || no 'the corrected test'
grep -qE 'OK \(|Skipped: 0' "$RUNNER_TEMP/p" && ok 'nothing skipped' || no 'skipped or red'
echo '== all integration tests of the field type'; it RichTextFieldTypeIntegrationTest && ok 'all of them' || no 'all of them'
composer check-cs > "$RUNNER_TEMP/s" 2>&1 && ok 'code style' || { no 'code style'; tail -40 "$RUNNER_TEMP/s"; }
[ "$B" = 4.6 ] && : ; vendor/bin/phpstan analyse -c phpstan.neon --no-progress > "$RUNNER_TEMP/s" 2>&1 && ok 'PHPStan' || { no 'PHPStan'; tail -40 "$RUNNER_TEMP/s"; }
echo '== scripts'; git diff --cached --stat; yarn install > "$RUNNER_TEMP/y" 2>&1 && ok 'yarn install' || { no 'yarn install'; tail -20 "$RUNNER_TEMP/y"; }
yarn -s prettier 'src/bundle/Resources/public/js/CKEditor/core/base-ckeditor.js' --write; yarn prettier-test > "$RUNNER_TEMP/y" 2>&1 && ok 'format' || { no 'format'; tail -20 "$RUNNER_TEMP/y"; }
yarn eslint-test > "$RUNNER_TEMP/y" 2>&1; e=$?; tail -40 "$RUNNER_TEMP/y"; [ $e = 0 ] && ok 'ESLint' || no 'ESLint'
echo '== DIFF OF THE SCRIPT'; git diff -- src; echo '== END'; git status --short | grep -v package | head; git diff -- src > "$W/script.diff"; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
