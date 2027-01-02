#!/usr/bin/env bash
# pic.sh: Nexus 1.2 in PHP without imagick: the sizes of pictures with the released setting, then with gd
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m"; cd "$HOME/m"; bad=0; ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "   exit $c"; [ $c = 0 ] && ok "$1 $2 ${3:-}" || { no "$1 $2 ${3:-}"; tail -25 "$O/x" | cut -c1-250; }; }
p(){ c=0; php "$H/$1.php" > "$O/x" 2>&1 || c=$?; grep -E '^ ' "$O/x"; [ $c = ${3:-0} ] && ok "$2" || { no "$2, exit $c"; tail -5 "$O/x" | cut -c1-300; }; }
php -m | grep -ciE '^imagick$' | sed 's/^/imagick in PHP: /'; command -v convert magick || echo "no ImageMagick"
run composer create-project se7enxweb/exponential-platform-nexus:v1.2.0.18 a; cd a || exit 1; head -5 config/packages/liip_imagine.yaml; grep -n IMAGEMAGICK .env
echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
cat > config/packages/zz_trial.yaml <<'Y'
services:
    trial.filters: {alias: liip_imagine.filter.manager, public: true}
    trial.imagine: {alias: liip_imagine, public: true}
    trial.variations: {alias: ibexa.field_type.ezimage.variation_service, public: true}
    trial.config: {alias: ibexa.config.resolver, public: true}
    trial.repository: {alias: ibexa.api.repository, public: true}
    trial.connection: {alias: ibexa.persistence.connection, public: true}
Y
run php bin/console cache:clear; run php bin/console exponential:install exponential-media --no-interaction
echo "#### as released"; p variation "as released no size can be made" 1
echo "#### gd"; sed -i 's/^    driver: .*/    driver: "gd"/' config/packages/liip_imagine.yaml; run php bin/console cache:clear; p variation "every size with gd"; p formats "kinds of pictures with gd"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
