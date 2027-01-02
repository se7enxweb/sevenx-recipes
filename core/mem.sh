#!/usr/bin/env bash
# mem.sh <template> <version>: what cache:clear uses, and which form of create-project works when PHP's command line has 128 MB
set -u; T=$1 V=$2 W=$3; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/m"; cd "$HOME/m"
E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8); SC=$(php -r 'echo PHP_CONFIG_FILE_SCAN_DIR;'); N=se7enxweb/$T:$V
limit(){ echo "memory_limit=$1" | sudo tee "$SC/99-limit.ini" > /dev/null; echo "-- php.ini: memory_limit $(php -r 'echo ini_get("memory_limit");')"; }
form(){ l=$1 d=$2; shift 2; c=0; "${E[@]}" "$@" > "$O/$d.log" 2>&1 < /dev/null || c=$?; k=$(grep -cE 'Allowed memory size' "$O/$d.log"); [ $c = 0 ] && echo "WORKS  $l" || { echo "FAILS  $l (exit $c, memory errors: $k)"; grep -E '\[KO\]|Allowed memory|rror' "$O/$d.log" | sort -u | head -4 | cut -c1-220; }; }
php -v | head -1; composer --version | head -1; C=$(command -v composer)
limit -1; form "composer create-project, no limit" a composer create-project "$N" a; cd a || exit 1
grep -A14 '"auto-scripts"' composer.json | grep console | sed 's/^ */   /'
peak(){ [ -d var/cache ] && [ "$1" = cold ] && mv var/cache "$O/c.$RANDOM$RANDOM"; c=0; "${E[@]}" PEAK="$O/peak" php -d memory_limit=-1 -d auto_prepend_file="$H/peak.php" bin/console cache:clear --env=$2 > "$O/n" 2>&1 < /dev/null || c=$?; echo "PEAK   $1 $2: $(tail -1 "$O/peak" 2>/dev/null) exit $c"; [ $c = 0 ] || sed 's/\x1b\[[0-9;]*m//g' "$O/n" | grep -vE '^ *$' | tail -12 | cut -c1-300; }
peak cold dev; peak warm dev
echo "APP_SECRET=$(openssl rand -hex 16)" >> .env.local; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"' >> .env.local
E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 SYMFONY_SECRET="$(openssl rand -hex 16)"); peak cold prod; peak warm prod; E=(env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8)
c=0; "${E[@]}" PEAK="$O/peak" php -d memory_limit=-1 -d auto_prepend_file="$H/peak.php" bin/console exponential:install $W --no-interaction > "$O/n" 2>&1 < /dev/null || c=$?; echo "PEAK   $W in dev, with the commands it starts, exit $c:"; tail -n +5 "$O/peak" | sort -rn | head -6 | cut -c1-120 | sed 's/^/       /'
P=vendor/se7enxweb/synergy/src/Symfony/Component/DependencyInjection/Compiler/Compiler.php
case $V in v6*) python3 -I - $P <<'X'
import sys
t=open(sys.argv[1]).read(); a='$pass->process($container);'; print('   places with a pass:',t.count(a))
open(sys.argv[1],'w').write(t.replace(a,a+" file_put_contents(getenv('PASSES'), sprintf(\"%d %d %s\\n\", memory_get_usage(true) >> 20, memory_get_peak_usage(true) >> 20, $pass::class), FILE_APPEND);"))
X
  mv var/cache "$O/c.passes"; "${E[@]}" PASSES="$O/passes" php -d memory_limit=-1 bin/console cache:clear > "$O/n" 2>&1 < /dev/null; echo "-- the passes that raise the highest use (now, highest, pass)"; awk '{if($2>p+4){print "   +"$2-p" MB: "$0} p=$2}' "$O/passes" | head -40; echo "   after the last pass: $(tail -1 "$O/passes")";; esac
cd ..
limit 128M
form "128M: composer create-project" b composer create-project "$N" b
form "128M: COMPOSER_MEMORY_LIMIT=-1 composer create-project" c env COMPOSER_MEMORY_LIMIT=-1 composer create-project "$N" c
form "128M: php -d memory_limit=-1 composer create-project" d php -d memory_limit=-1 "$C" create-project "$N" d
form "128M: create-project --no-scripts" f composer create-project "$N" f --no-scripts
cd f && { form "128M: php -d memory_limit=-1 bin/console cache:clear" g php -d memory_limit=-1 bin/console cache:clear; }
echo DONE
