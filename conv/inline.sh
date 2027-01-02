#!/usr/bin/env bash
# inline.sh <version> <alias>: the option --correct-inline-tags in a complete project, in its default environment; then pages are opened
set -uo pipefail; V=$1 A=$2 P=se7enxweb/ezplatform-xmltext-fieldtype; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; short(){ grep -vE '^ *$|Deprecat' "$1" | tail -"$2" | cut -c1-300; }
composer create-project "se7enxweb/exponential-platform-legacy:$V" p --no-progress --no-ansi > "$O/c" 2>&1 && ok "create-project $V" || { no create-project; short "$O/c" 20; exit 1; }; cd p
{ echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_%kernel.environment%.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local
composer config repositories.package "{\"type\":\"path\",\"url\":\"../package\",\"options\":{\"symlink\":false,\"versions\":{\"$P\":\"$A\"}}}"; composer update "$P" --no-ansi --no-progress > "$O/u" 2>&1 && ok "update with the branch" || { no "update with the branch"; short "$O/u" 15; }
diff -r ../package/lib "vendor/$P/lib" && diff -r ../package/bundle "vendor/$P/bundle" && ok "the branch is installed" || { no "the branch is not installed"; exit 1; }
[ -f bin/install-legacy-links ] && { mkdir -p src/LegacyRoot/var/site/storage; php bin/install-legacy-links > /dev/null 2>&1; }
php bin/console exponential:install exponential-oss -n > "$O/x" 2>&1 && ok database || { no database; short "$O/x" 8; exit 1; }
mkdir -p templates/inline_tag_test config/packages; echo '<main>{{ ibexa_render_field(content, "body") }}</main>' > templates/inline_tag_test/full.html.twig
printf '%s\n' 'ibexa:' '    system:' '        default:' '            content_view:' '                full:' '                    inline_tag_test:' "                        template: 'inline_tag_test/full.html.twig'" '                        match:' '                            Identifier\ContentType: [inline_tag_test]' > config/packages/inline_tag_test.yaml
echo '<dfn title="{{ params.title|default("") }}">{{ content|raw }}</dfn>' > templates/inline_tag_test/term.html.twig
printf '%s\n' 'ibexa_fieldtype_richtext:' '    custom_tags:' '        test_term:' "            template: 'inline_tag_test/term.html.twig'" "            icon: '/bundles/ibexaicons/img/all-icons.svg#tag'" '            is_inline: true' '            attributes:' '                title:' '                    type: string' > config/packages/inline_tag_term.yaml
php bin/console cache:clear > "$O/cc" 2>&1 && ok cache:clear || { no cache:clear; short "$O/cc" 8; exit 1; }
php bin/console about 2>/dev/null | grep -E '^ *(Environment|Debug) ' ; php "$H/inline.php" create "$O/ids" || { no "texts stored"; exit 1; }
nohup php -S 127.0.0.1:8080 -t public public/index.php > "$O/server" 2>&1 & for i in $(seq 1 30); do curl -s -o /dev/null http://127.0.0.1:8080/ && break; sleep 2; done
echo "== pages before"; php "$H/inline.php" page "$O/ids" before || true
run(){ echo "== php bin/console ezxmltext:convert-to-richtext $*"; php bin/console ezxmltext:convert-to-richtext "$@" > "$O/r" 2>&1; e=$?; grep -v '^ *$' "$O/r" | cut -c1-260 | sed 's/^/  | /' | tail -30; echo "  exit $e"; }
php "$H/inline.php" state "$O/ids" > "$O/s0"; run --correct-inline-tags --dry-run; php "$H/inline.php" state "$O/ids" > "$O/s1"; [ $e = 1 ] && grep -q '^4 field(s) would be corrected' "$O/r" && cmp -s "$O/s0" "$O/s1" && ok "dry run: 4 fields named, nothing changed" || no "dry run"
run --correct-inline-tags; [ $e = 1 ] && grep -q '^4 field(s) were corrected' "$O/r" && ok "4 fields corrected, the unknown tag named" || no "correction"
php "$H/inline.php" check "$O/ids" && ok "stored texts" || no "stored texts"
run --correct-inline-tags; grep -q '^0 field(s) were corrected' "$O/r" && ok "second run corrects nothing" || no "second run"
php bin/console cache:clear > /dev/null 2>&1; php bin/console cache:pool:clear --all > /dev/null 2>&1 && ok "cache cleared" || no "cache cleared"
echo "== pages after"; php "$H/inline.php" page "$O/ids" after && ok "pages with the corrected texts" || { no pages; tail -n 5 "$O/server" | cut -c1-300; }
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
