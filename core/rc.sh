#!/usr/bin/env bash
# rc.sh <skeleton:version>: a new project with the recipes of our branch
set -u; S=$1; O=$RUNNER_TEMP/o; mkdir -p "$O"; bad=0; B=hide-platform-tables-in-new-projects
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }; q(){ sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -vE '^ *[{]"message"|^ *$' | tail -"${2:-30}" | cut -c1-220 | sed 's/^/   /'; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; q "$O/x" 40; }; }
run composer create-project "se7enxweb/$S" p --no-install --no-scripts --no-progress --no-ansi; must create-project; cd p
python3 -I - $B <<'P'
import json,sys
d=json.load(open('composer.json'))
d['extra']['symfony']['endpoint']=['https://raw.githubusercontent.com/ibexa/recipes/flex/main/index.json','https://raw.githubusercontent.com/se7enxweb/sevenx-recipes/%s/index.json'%sys.argv[1],'flex://defaults']
json.dump(d,open('composer.json','w'),indent=4)
P
export APP_ENV=dev; run composer install --no-scripts --no-progress --no-ansi; must "composer install"
for p in exponential-platform-dxp exponential-platform-dxp-core; do echo "   $p $(composer show se7enxweb/$p 2>/dev/null | sed -n 's/^versions *: //p')"; done
grep -B2 -A2 hide_platform_tables config/packages/ibexa.yaml && ok "the recipe of our branch brought the setting" || no "no setting"
python3 -I -c "import json;print('  ',json.load(open('symfony.lock')).get('se7enxweb/exponential-platform-dxp',{}).get('recipe'))"
sed -i 's#^DATABASE_URL=.*#DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"#' .env; grep -q '^DATABASE_URL=' .env || echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env
run php bin/console cache:clear; must "cache:clear"
php bin/console debug:config ibexa orm --no-ansi 2>/dev/null | grep -i hide
run php bin/console exponential:install exponential-oss -n; must "exponential:install"
mkdir -p src/Entity; printf '<?php\nnamespace App\\Entity;\nuse Doctrine\\ORM\\Mapping as ORM;\n/** @ORM\\Entity @ORM\\Table(name="trial_note") */\n#[ORM\\Entity]\n#[ORM\\Table(name: "trial_note")]\nclass TrialNote { /** @ORM\\Id @ORM\\GeneratedValue @ORM\\Column(type="integer") */ #[ORM\\Id] #[ORM\\GeneratedValue] #[ORM\\Column(type: "integer")] public ?int $id = null; }\n' > src/Entity/TrialNote.php
upd(){ run php bin/console doctrine:schema:update --dump-sql --no-ansi; grep -vE '^ *[{]"message"' "$O/x" > "$O/$1"; echo "   $1: DROP $(grep -ciE '\bDROP\b' "$O/$1"), names of the platform $(grep -ciE '\b(ez|ibexa_)[a-z_]+' "$O/$1"), trial_note $(grep -c trial_note "$O/$1"), lines $(wc -l < "$O/$1")"; }
upd with; [ "$(grep -ciE '\bDROP\b|\b(ez[a-z]|ibexa_)' "$O/with")" = 0 ] && ok "no table of the platform is named" || { no "tables of the platform are named"; q "$O/with" 15; }
echo "   managers:"; php bin/console debug:config doctrine orm --no-ansi 2>/dev/null | grep -E 'mappings|entity_managers|^ {8}[a-z_]+:' | head
sed -i 's/hide_platform_tables: true/hide_platform_tables: false/' config/packages/ibexa.yaml; php bin/console cache:clear > /dev/null 2>&1; upd without
[ "$(grep -ciE '\bDROP\b|\b(ez[a-z]|ibexa_)' "$O/without")" -gt 0 ] && ok "without the setting they are named" || no "the counter check shows nothing"
sed -i 's/hide_platform_tables: false/hide_platform_tables: true/' config/packages/ibexa.yaml; php bin/console cache:clear > /dev/null 2>&1
run php bin/console doctrine:migrations:diff -n --no-ansi; q "$O/x" 6; cat migrations/*.php 2>/dev/null | grep addSql | cut -c1-200 | head
run php bin/console lint:container; must "lint:container"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
