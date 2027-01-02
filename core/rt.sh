#!/usr/bin/env bash
# rt.sh <name> <constraint>: the prepared change of a template, with the corrected rich text package as its minimum and in its lock
set -u; N=$1 C=$2 W=$GITHUB_WORKSPACE; O=$RUNNER_TEMP/o; mkdir -p "$O" "$W/out"; bad=0; cd "$W/src"
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
run(){ echo "== $*"; c=0; "$@" > "$O/x" 2>&1 || c=$?; echo "   exit $c"; }; must(){ [ $c = 0 ] && ok "$1" || { no "$1"; tail -40 "$O/x" | cut -c1-240; }; }
run patch -p1 --no-backup-if-mismatch -i "$W/trial/pre/$N.diff"; must "the prepared change"
python3 -I - "$C" <<'X' && ok "the minimum" || no "the minimum"
import re,sys
s=open('composer.json').read(); n,k=re.subn(r'(\n( +)"se7enxweb/site-bundle": [^\n]*,\n)', lambda m: m.group(1)+m.group(2)+'"se7enxweb/fieldtype-richtext": "%s",\n'%sys.argv[1], s, count=1)
open('composer.json','w').write(n); sys.exit(k!=1)
X
[ -n "${RT:-}" ] && { V=${C#^}; composer config repositories.rt "{\"type\":\"path\",\"url\":\"$W/rt\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/fieldtype-richtext\":\"$V\"}}}"; echo "   the coming version $V from $(git -C "$W/rt" rev-parse HEAD)"; }
run composer install --no-progress --no-ansi --no-scripts; echo "   (the lock is older than composer.json until the next command)"; git add -A -- composer.json composer.lock; cp symfony.lock "$O/sl"; git status --short -- . ':!vendor' | head
run composer update se7enxweb/fieldtype-richtext se7enxweb/bcwebsitestatistics --minimal-changes --no-scripts --no-progress --no-ansi; must "composer update"; grep -E '^  - (Upgr|Down|Inst|Remov)|advisor' "$O/x" | sort -u | cut -c1-160
run composer validate --no-check-publish; must validate; run composer audit --locked --no-ansi; tail -12 "$O/x"
for p in fieldtype-richtext bcwebsitestatistics synergy; do echo "   $p $(composer show --locked se7enxweb/$p 2>/dev/null | sed -n 's/^versions *: //p')"; done
git reset -q; rm -rf vendor; git add -A -- .; echo "#### files"; git diff --cached --stat | tail -30; git diff --cached -- symfony.lock composer.json | cut -c1-170
git diff --cached --binary > "$W/out/$N.diff"; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
