#!/usr/bin/env bash
# trial/order.sh <template folder> <recipes of master> <changed recipes>
# other orders of the bundles: does the own secret reach Symfony and the web tokens?
set -u; T=$1; OLD=$2; NEW=$3; O=$RUNNER_TEMP/o; HERE=$(cd "$(dirname "$0")"; pwd); mkdir -p $O; bad=0; fail(){ echo "::error::$1"; bad=1; }
sed -n "/^cat > \$O\/eff.php <<'X'/,/^X\$/p" $HERE/accept.sh | sed '1d;$d' > $O/eff.php; php -l $O/eff.php > /dev/null || fail "eff.php"
sec(){ for e in dev prod; do rm -rf var/cache; APP_ENV=$e APP_DEBUG=0 php bin/console cache:clear > $O/log.$1.$e 2>&1; q=$?; printf "$e: $(APP_ENV=$e APP_DEBUG=0 php $O/eff.php 2>/dev/null), cache:clear exit $q; "; done; }
for p in a b; do cp -r $T $O/$p; cd $O/$p; [ $p = a ] && R=$OLD || { R=$NEW; cat $O/a/composer.lock > composer.lock; }
 python3 - $R <<'X'
import json,sys
d=json.load(open('composer.json')); e=d['extra']['symfony']; s=json.dumps(e['endpoint']); assert 'sevenx-recipes/master/' in s
e['endpoint']=json.loads(s.replace('sevenx-recipes/master/','sevenx-recipes/%s/'%sys.argv[1])); json.dump(d,open('composer.json','w'),indent=4,ensure_ascii=False)
X
 composer update -n --no-progress --no-ansi > $O/$p.log 2>&1; echo "$p: composer exit $?; $(composer show --locked se7enxweb/exponential-platform-dxp-core | grep ^versions)"; cat config/bundles.php > $O/$p.bundles; done
export OWN=$(openssl rand -hex 32)
for w in as_installed token_bundle_first framework_last; do for p in a b; do cd $O/$p; printf 'DATABASE_URL="sqlite:///%%kernel.project_dir%%/var/data_%%kernel.environment%%.db"\nAPP_SECRET=%s\n' $OWN > .env.local; cat $O/$p.bundles > config/bundles.php
 W=$w php -r '$b=require "config/bundles.php"; $f="Symfony\\Bundle\\FrameworkBundle\\FrameworkBundle"; $l="Lexik\\Bundle\\JWTAuthenticationBundle\\LexikJWTAuthenticationBundle"; $w=getenv("W"); if($w!=="as_installed"){ $x=$b[$f]; $y=$b[$l]; unset($b[$l]); if($w==="framework_last") unset($b[$f]); $b=[$l=>$y]+$b; if($w==="framework_last") $b[$f]=$x; file_put_contents("config/bundles.php","<?php\nreturn ".var_export($b,true).";\n"); } $k=array_map(fn($c)=>basename(strtr($c,"\\","/")),array_keys($b)); echo "$w: ",implode(", ",array_slice($k,0,3))," ... ",end($k),"\n";'
 x=$(sec $p); echo "  $p: $x"; [ $p = a ] && xa=$x; for e in dev prod; do grep -qE 'exit [1-9]' <<< "$x" && grep -m1 -A3 -E '^In ' $O/log.$p.$e | tr '\n' ' ' | cut -c1-300 && echo; done
 [ $p = a ] && continue
 if [ $w = framework_last ]; then [ "$(grep -oE 'exit [0-9]+' <<< "$x")" = "$(grep -oE 'exit [0-9]+' <<< "$xa")" ] || fail "$w: other result than today"; else [ "$(grep -o 'used: own, tokens signed with: own, cache:clear exit 0' <<< "$x" | wc -l)" = 2 ] || fail "$w: the own secret does not count"; fi; done; done
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
