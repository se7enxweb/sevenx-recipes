#!/usr/bin/env bash
# tags.sh: the three steps of doc/custom-tags.md, taken from the file itself, in a starter as it is downloaded
set -u; bad=0; B='Exponential\Platform\CustomTags\ExponentialPlatformCustomTagsBundle'
fail(){ echo "::error::$1"; bad=1; }
vers(){ python3 -c "
import json; d=json.load(open('composer.lock'))
for s in ('packages','packages-dev'):
    for p in d[s]: print(p['name'],p['version'])" | sort; }
con(){ # environment, command
 local e=$1; shift; c=0; APP_ENV=$e APP_DEBUG=0 php bin/console "$@" --no-ansi > ../o 2>&1 || c=$?; echo "  $e: php bin/console $*: exit $c"; [ $c = 0 ] || { grep -vE '^ *$' ../o | head -12 | cut -c1-300; fail "$e $*"; }; }
S=$(grep -oE 'composer require se7enxweb/exponential-platform-custom-tags-bundle:[^`]+' doc/custom-tags.md | head -1); echo "step 1 as written: $S"
{ echo "APP_SECRET=$(openssl rand -hex 32)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/t.db"'; } > .env.local
echo "== before"; for e in dev prod; do con $e cache:clear; done; vers > ../before; cp config/bundles.php ../bundles.before
echo "== step 1"; r=0; $S --no-interaction --no-progress --no-ansi > ../r.log 2>&1 || r=$?; echo "  exit $r"; [ $r = 0 ] || { grep -vE '^ *$' ../r.log | tail -45 | cut -c1-360; fail 'step 1'; }
grep -E 'Configuring |advisories|Lock file operations' ../r.log | head; vers > ../after; echo "  packages that changed:"; diff ../before ../after | grep '^[<>]' | head -40
echo "== step 2"; if grep -qF "$B" config/bundles.php; then echo "  Flex registered the bundle"; else echo "  not registered by Flex; registered by hand"; python3 - <<'Y'
p='config/bundles.php'; s=open(p).read(); i=s.rindex('];'); open(p,'w').write(s[:i]+"    Exponential\\Platform\\CustomTags\\ExponentialPlatformCustomTagsBundle::class => ['all' => true],\n"+s[i:])
Y
fi; diff ../bundles.before config/bundles.php
echo "== step 3"; con prod assets:install; con prod cache:clear; con dev cache:clear
echo "== result"; for e in prod dev; do con $e exponential:custom-tags:list; done; head -40 ../o | cut -c1-170
for t in callout collapsible_section video_player; do grep -q "$t" ../o && echo "  $t: there" || fail "$t is missing"; done
con dev debug:config ibexa_fieldtype_richtext custom_tags; grep -cE '^ {0,8}(callout|video_player|Ausklappbarer_Textabschnitt|collapsible_section):' ../o
con prod lint:container; git status --short | grep -vE '^.. (vendor|public/bundles)/' | head -20
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
