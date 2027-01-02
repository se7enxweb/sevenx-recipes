#!/usr/bin/env bash
# both.sh: in the current project, the first page of a fresh server on PHP with OPcache, before and after the two corrections
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 "$@" < /dev/null; }; O=${O:-$RUNNER_TEMP/o}; n=0
look(){ n=$((n+1)); [ "${CLEAR:-1}" = 0 ] || E php bin/console cache:clear > "$O/cc" 2>&1 || tail -5 "$O/cc"; E php ${OPT:-} -S 127.0.0.1:$((8100+n)) -t public > "$O/srv$n" 2>&1 & sleep 3
  for i in 1 2; do s=$(curl -s -L -o "$O/b$i" -w '%{http_code}' "http://127.0.0.1:$((8100+n))$2"); echo "$1, $2, request $i: $s, $(stat -c %s "$O/b$i") bytes, messages of PHP in the page: $(grep -cE 'Deprecated(</b>)?:' "$O/b$i"), title:$(grep -oE '<title>[^<]{0,70}' "$O/b$i" | head -1 | cut -c8-), ends: $(tail -c 300 "$O/b$i" | grep -c '</html>')"; done; }
K=vendor/se7enxweb/synergy/src/Symfony/Component/HttpKernel/Kernel.php; [ -f $K ] || K=vendor/symfony/http-kernel/Kernel.php
php -v | head -1; echo "kernel: $K"; ls vendor/se7enxweb/*/src/contracts/MVC/Symfony/ErrorHandler/Php82HideDeprecationsErrorHandler.php; for p in ${PAGES:-/}; do look "before" $p; done
for p in ${PAGES:-/}; do CLEAR=0 look "before, new server start without cache:clear" $p; CLEAR=0 look "before, one more server start without cache:clear" $p; OPT="-d opcache.enable=0" look "before, control with OPcache off" $p; done
cp $K "$O/K"; cp composer.json "$O/cj"
composer config extra.runtime.error_handler '\Ibexa\Contracts\Core\MVC\Symfony\ErrorHandler\Php82HideDeprecationsErrorHandler'; E composer dump-autoload > "$O/x" 2>&1; echo "dump-autoload: $?"; grep -n error_handler vendor/autoload_runtime.php; for p in ${PAGES:-/}; do look "only the setting of the template" $p; done
sed -i 's/^\( *\)\$errorLevel = error_reporting(\\E_ALL ^ \\E_WARNING);/\1$errorLevel = error_reporting();\n\1error_reporting($errorLevel \& ~\\E_WARNING);/' $K; diff "$O/K" $K
for p in ${PAGES:-/}; do look "both corrections" $p; done; cp "$O/cj" composer.json; E composer dump-autoload > /dev/null 2>&1; for p in ${PAGES:-/}; do look "only the correction of Synergy" $p; done
