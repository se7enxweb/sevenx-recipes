#!/usr/bin/env bash
# other.sh <package:version> <install arguments>: is another template affected too, and do the corrections help there?
set -u; O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; H=$(cd "$(dirname "$0")"; pwd); cd "$HOME/plain"; E(){ env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 "$@" < /dev/null; }
P=$1; shift; E composer create-project $P p > "$O/x" 2>&1; echo "create-project $P: exit $?"; cd p || exit 1; cp .env .env.local; { echo "APP_SECRET=$(openssl rand -hex 16)"; echo 'DATABASE_URL="sqlite:///%kernel.project_dir%/var/data.db"'; echo MESSENGER_TRANSPORT_DSN=sync://; } >> .env.local
E php bin/console exponential:install "$@" > "$O/x" 2>&1; echo "install: exit $?"; O="$O" PAGES="/admin/login /" bash "$H/both.sh"
