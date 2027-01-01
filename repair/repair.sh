#!/usr/bin/env bash
# repair.sh <database> <administration>: pages fail, the migrations create the tables and change nothing else
set -euo pipefail
T="$GITHUB_WORKSPACE/trial"; D="$T/repair/dump.sh"; W="$RUNNER_TEMP"
pages() { php "$T/files/tests/DualKernel/admin_pages.php" http://127.0.0.1:8080 "$1" /dashboard /nglayouts/admin/mappings/list /nglayouts/admin/layouts/list /nglayouts/admin/shared_layouts/list; }
if pages "$2"; then echo "RESULT before: passed"; else echo "RESULT before: failed"; fi
M='php bin/console doctrine:migrations:migrate --configuration=vendor/se7enxweb/layouts-core/migrations/doctrine.yaml'
bash "$D" "$1" others "$W/a.sql"
$M --no-interaction
bash "$D" "$1" others "$W/b.sql"
diff "$W/a.sql" "$W/b.sql" && echo "RESULT other tables: unchanged"
pages "$2"
mkdir -p src/Trial; cp "$T/repair/LayoutTrialCommand.php" src/Trial/
printf 'services:\n    App\\Trial\\LayoutTrialCommand: { autowire: true, autoconfigure: true }\n' > config/packages/zz_trial.yaml
php bin/console cache:clear
php bin/console trial:layout
pages "$2"
bash "$D" "$1" layouts "$W/c.sql"; bash "$D" "$1" others "$W/b.sql"
$M --no-interaction
bash "$D" "$1" layouts "$W/d.sql"; bash "$D" "$1" others "$W/e.sql"
diff "$W/c.sql" "$W/d.sql" && diff "$W/b.sql" "$W/e.sql" && echo "RESULT second run: nothing changed"
