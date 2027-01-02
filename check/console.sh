#!/usr/bin/env bash
# console.sh: composer install and cache:clear of Nexus 1.1.0.22 in dev with the php.ini-development of PHP, before and after the two corrections
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; cd "$HOME/plain"
E(){ env -i HOME="$HOME" PATH="$PATH" USER=runner LANG=C.UTF-8 "$@" < /dev/null; }
E composer create-project "se7enxweb/exponential-platform-nexus:$1" p --no-scripts --no-interaction > "$O/x" 2>&1; echo "create-project without scripts: $?"; cd p || { tail "$O/x"; exit 1; }
php -v | head -1; php -r 'printf("display_errors=%s log_errors=%s error_reporting=%s output_buffering=%s opcache.enable_cli=%s html_errors=%s\n",ini_get("display_errors"),ini_get("log_errors"),ini_get("error_reporting"),ini_get("output_buffering"),ini_get("opcache.enable_cli"),ini_get("html_errors"));'
cp .env .env.local; { echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data_dev.db"'; } >> .env.local
K=vendor/se7enxweb/synergy/src/Symfony/Component/HttpKernel/Kernel.php
look(){ for c in "composer run-script post-install-cmd" "php bin/console cache:clear" "php bin/console cache:clear"  "php bin/console about"; do s=0; E $c > "$O/out" 2> "$O/err" || s=$?; echo "$1 | $c: exit $s, Deprecated on stdout $(grep -c 'Deprecated:' "$O/out"), on stderr $(grep -c 'Deprecated:' "$O/err"), headers message: $(cat "$O/out" "$O/err" | grep -c 'Session ini settings')"; [ "$s" = 0 ] || [ "$1" != "all three" ] || cat "$O/out" "$O/err" | grep -v '^ *$' | tail -25 | cut -c1-250; done; cat "$O/out" "$O/err" | grep -m2 'Deprecated:' | cut -c1-250; }
look before
composer config extra.runtime.error_handler '\Ibexa\Contracts\Core\MVC\Symfony\ErrorHandler\Php82HideDeprecationsErrorHandler'; E composer dump-autoload --no-scripts > /dev/null 2>&1; grep -c Php82Hide vendor/autoload_runtime.php; look 'only the setting'
patch -d vendor/se7enxweb/synergy -p1 < "$H/syn-1-fix.patch"; look both
python3 -I - <<'P'
for p,a in(('bin/console',"if (!is_dir("),('public/index.php',"require_once dirname(__DIR__)")):
    s=open(p).read(); assert a in s,p
    open(p,'w').write(s.replace(a,"// early level\nerror_reporting(error_reporting() & ~\\E_DEPRECATED);\n\n"+a,1))
P
php -l bin/console; php -l public/index.php; look 'all three'; grep -cE 'Deprecated:' "$O/out" "$O/err"
php bin/console exponential:install exponential-media --no-interaction > "$O/x" 2>&1; echo "install: $?, Deprecated $(grep -c 'Deprecated:' "$O/x")"; tail -3 "$O/x"
php bin/console cache:clear > /dev/null 2>&1; E php -S 127.0.0.1:8099 -t public > "$O/srv" 2>&1 & sleep 3
for p in / / /legacy_admin/user/login; do s=$(curl -s -L -o "$O/b" -w '%{http_code}' "http://127.0.0.1:8099$p"); echo "page $p: $s, $(stat -c %s "$O/b") bytes, PHP messages $(grep -cE 'Deprecated(</b>)?:' "$O/b"), title:$(grep -oE '<title>[^<]{0,80}' "$O/b" | head -1), ends $(tail -c 300 "$O/b" | grep -c '</html>')"; done
patch -R -d vendor/se7enxweb/synergy -p1 < "$H/syn-1-fix.patch"; look 'the setting and the early level, without Synergy'
