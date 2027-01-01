#!/usr/bin/env bash
# nexus.sh <version of Nexus>: does "composer ibexa-assets" bring a changed script of the editor into the built administration?
set -u; V=$1; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O"; ok(){ echo "PASS $1"; }; die(){ echo "::error::FAIL $1"; tail -25 "$2" | cut -c1-300; echo "RESULT red"; exit 1; }
composer create-project se7enxweb/exponential-platform-nexus:$V p --no-progress --no-ansi --no-scripts > "$O/c" 2>&1 && ok "create-project $V" || die create-project "$O/c"; cd p
{ echo APP_ENV=prod; echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; echo MAILER_DSN=null://null; echo SEARCH_ENGINE=legacy; echo "JWT_PASSPHRASE=$(openssl rand -hex 16)"; } >> .env.local; export APP_ENV=prod APP_DEBUG=0
composer run-script post-install-cmd > "$O/x" 2>&1 && ok "install scripts" || { echo "  the install scripts ended with an error:"; tail -6 "$O/x" | cut -c1-300; }
yarn install --non-interactive --network-timeout 600000 > "$O/x" 2>&1 && ok "yarn install" || die "yarn install" "$O/x"
composer ibexa-assets > "$O/x" 2>&1 && ok "composer ibexa-assets, released state" || die "composer ibexa-assets, released state" "$O/x"
sum(){ grep -rl --include='*.js' 'ibexa-custom-tag__header-title' public/assets | sort | xargs -r cat | sha256sum | cut -c1-12; }; n=$(grep -rl --include='*.js' 'ibexa-custom-tag__header-title' public/assets | wc -l); one=$(sum); echo "  built scripts with the custom tags: $n, checksum $one, fieldtype-richtext $(composer show se7enxweb/fieldtype-richtext | sed -n 's/^versions *: //p')"; [ "$n" -gt 0 ] || die "no built script found" "$O/x"
B=main; case $V in v6*) B=6.x;; esac; W=vendor/se7enxweb/fieldtype-richtext/src/bundle/Resources/public/js/CKEditor/custom-tags
for f in block-custom-tag/custom-tag-editing.js block-custom-tag/custom-tag-settings-command.js inline-custom-tag/inline-custom-tag-editing.js; do cmp -s "$W/$f" "$H/orig/$B/$(basename $f)" || die "the installed $f is not the file the change was made for" "$O/x"; cat "$H/cure/$B/$(basename $f)" > "$W/$f"; done
[ "$(sum)" = "$one" ] && ok "the built administration is the old one before the command"
composer ibexa-assets > "$O/x" 2>&1 && ok "composer ibexa-assets, with the change" || die "composer ibexa-assets, with the change" "$O/x"
two=$(sum); [ "$one" != "$two" ] && ok "the built administration has the change, checksum $two" || die "the built administration did not change" "$O/x"; echo "RESULT green"
