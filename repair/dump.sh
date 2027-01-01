#!/usr/bin/env bash
# dump.sh <mariadb|postgresql|sqlite> <others|layouts> <file>: schema and data without, or only of, the tables nglayouts_*
set -euo pipefail
v=-v; [ "$2" = layouts ] && v=
case "$1" in
mariadb) t=$(docker exec db mariadb -N -uroot -proot exponential -e 'SHOW TABLES' | grep $v '^nglayouts_')
  docker exec db mariadb-dump -uroot -proot --skip-comments --skip-dump-date --skip-extended-insert exponential $t > "$3" ;;
postgresql) o=-T; [ "$2" = layouts ] && o=-t
  docker exec db pg_dump -Uexponential $o 'nglayouts_*' exponential | grep -v 'restrict ' > "$3" ;;
sqlite) t=$(sqlite3 var/data_dev.db "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'" | grep $v '^nglayouts_')
  : > "$3"; for x in $t; do sqlite3 var/data_dev.db ".dump $x" >> "$3"; done ;;
esac
echo "dump $2: $(wc -l < "$3") lines"
test "$(wc -l < "$3")" -gt 20
