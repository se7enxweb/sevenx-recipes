#!/usr/bin/env bash
# demo.sh: the commands of the notes of site-installer-bundle 5.0.0.1 in a new project, then the installation of netgen-media on MySQL
set -u; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m"; cd "$HOME/m"; bad=0; N=$GITHUB_WORKSPACE/new
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; [ $c = 0 ] && ok "$1 $2 ${3:-}" || { no "$1 $2 ${3:-}"; tail -40 "$O/x" | cut -c1-250; }; }
q(){ mysql -h127.0.0.1 -uroot -proot demo -N -e "$1" 2>/dev/null; }
run composer create-project se7enxweb/exponential-platform-nexus:v6.0.0.5 a; cd a || exit 1
v(){ composer show 2>/dev/null | grep -E 'media-site-data|site-installer-bundle' | awk '{print "   "$1,$2}'; }; v
# the packages as if they were published: a copy with the version number, no link
composer config repositories.data "{\"type\":\"path\",\"url\":\"$N/media-site-data\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/media-site-data\":\"4.0.0.2\"}}}"
composer config repositories.installer "{\"type\":\"path\",\"url\":\"$N/site-installer-bundle\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/site-installer-bundle\":\"5.0.0.1\"}}}"
sed -i 's#"netgen/media-site-data": "[^"]*"#"se7enxweb/media-site-data": "^4.0.0.2"#' composer.json; grep media-site-data composer.json
run composer update se7enxweb/site-installer-bundle se7enxweb/media-site-data netgen/media-site-data; grep -E '^ *- (Upgrading|Installing|Removing|Downgrading|Locking)' "$O/x" | sort -u
v > "$O/v"; cat "$O/v"; grep -q 'se7enxweb/media-site-data 4.0.0.2' "$O/v" && grep -q 'site-installer-bundle 5.0.0.1' "$O/v" && ! grep -q 'netgen/media-site-data' "$O/v" && ok "both new packages" || no "both new packages"
[ -d vendor/netgen/media-site-data ] && no "the old package is still there" || ok "the old package is gone"
run php bin/console cache:clear
echo 'DATABASE_URL="mysql://root:root@127.0.0.1:3306/demo?serverVersion=8.4.0&charset=utf8mb4"' >> .env.local
run php bin/console cache:clear
run php bin/console exponential:install netgen-media --no-interaction; tail -5 "$O/x" | cut -c1-200
t=$(q "SHOW TABLES LIKE 'ibexa_content_field'"); [ -n "$t" ] && C=ibexa_content_field K=ibexa_email || C=ezcontentobject_attribute K=ezemail; U=$([ -n "$t" ] && echo ibexa_user || echo ezuser)
n=$(q "SELECT COUNT(*) FROM $C"); echo "   $n fields"; [ "${n:-0}" -gt 1000 ] && ok "the demo content" || no "the demo content"
e=$(q "SELECT COUNT(*) FROM $C WHERE data_type_string='$K' AND data_text LIKE '%@example.com'"); r=$(q "SELECT COUNT(*) FROM $C WHERE data_type_string='$K' AND data_text LIKE '%@%' AND data_text NOT LIKE '%@example.com'"); echo "   recipients: $e at example.com, $r others"; [ "${e:-0}" -gt 0 ] && [ "$r" = 0 ] && ok recipients || no recipients
r=$(q "SELECT COUNT(*) FROM $U WHERE email NOT LIKE '%@example.com'"); [ "$r" = 0 ] && ok accounts || no "accounts: $r others"
f=$(find public/var/site/storage -type f 2>/dev/null | wc -l); s=$(find vendor/se7enxweb/media-site-data/netgen-media/storage -type f | wc -l); echo "   $f files of $s"; [ "$s" -gt 0 ] && [ "$f" -ge "$s" ] && ok "the pictures" || no "the pictures"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
