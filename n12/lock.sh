#!/usr/bin/env bash
# lock.sh: the lock of the next version
set -u; . "$(dirname "$0")/lib.sh"; php -v | head -1; composer --version | head -1; mkdir -p "$W/out"; cd "$W/src"; git log -1 --format='source %H'; cp composer.lock "$O/before.lock"
must composer update 'se7enxweb/*' --with-dependencies --minimal-changes --no-install --no-scripts --no-progress --no-ansi; grep -E '^  - ' "$O/x" | sort -u | cut -c1-170
must composer validate --no-check-all --no-check-publish; must composer audit --locked --abandoned=ignore --no-ansi; tell 4
python3 -I - "$O/before.lock" composer.lock <<'P'
import json,sys
a,b=({p['name']:p['version'].lstrip('v') for k in('packages','packages-dev') for p in json.load(open(f))[k]} for f in sys.argv[1:])
r=[f"| `{n}` | {a.get(n,'not installed')} | {b.get(n,'removed')} |" for n in sorted(set(a)|set(b)) if a.get(n)!=b.get(n)]
print('#### the table of the note:',len(r)); print('\n'.join(r))
P
git diff --stat; cp composer.lock "$W/out/composer.lock"; echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
