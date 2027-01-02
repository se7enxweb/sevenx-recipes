#!/usr/bin/env bash
# c46idx.sh: does exponential:reindex empty Doctrine's list of queries in a whole project in dev? (Nexus 1.2 with its demo)
set -u; H=$(cd "$(dirname "$0")"; pwd); O=$RUNNER_TEMP/o; mkdir -p "$O" "$HOME/plain"; bad=0; U='mysql://root:root@127.0.0.1:3306/exponential'
ok(){ echo "PASS $1"; }; no(){ echo "::error::FAIL $1"; bad=1; }
must(){ c=0; /usr/bin/time -f 'peak %M KB' "$@" > "$O/x" 2>&1 < /dev/null || c=$?; echo "== ${*:1:5}: exit $c, $(grep -E '^peak' "$O/x")"; grep -E '^LIST' "$O/x"; [ $c = 0 ] || { no "$*"; tail -30 "$O/x" | cut -c1-300; }; }
sudo apt-get install -y time > /dev/null 2>&1; php -v | head -1; cd "$HOME/plain"; N=exponential-platform-nexus
must composer create-project "se7enxweb/$N:dev-x" p --no-interaction --repository "{\"type\":\"path\",\"url\":\"$GITHUB_WORKSPACE/src12\",\"options\":{\"symlink\":false,\"versions\":{\"se7enxweb/$N\":\"dev-x\"}}}"; cd p || exit 1
V=$(docker exec db mariadb -N -h127.0.0.1 -uroot -proot -e 'SELECT VERSION()' | grep -oE '^[0-9.]+'); echo "DATABASE_URL=\"$U?serverVersion=mariadb-$V&charset=utf8mb4\"" >> .env.local; grep -hE '^APP_ENV' .env .env.local
must php bin/console exponential:install exponential-media --no-interaction
C=$(composer show se7enxweb/exponential-platform-dxp-core --path 2>/dev/null | awk '{print $2}'); F="$C/src/bundle/Core/Command/ReindexCommand.php"; Y="$C/src/bundle/Core/Resources/config/commands.yml"
# The list is counted at the end of the command, and at its longest: $GLOBALS['l'] is filled by a listener of the console
cat > "$O/count.php" <<'P'
<?php // adds to the command: the number of queries in the list after every portion
$f = $argv[1]; $s = file_get_contents($f);
$s = str_replace("    private function indexPortion(\n", "    private function countList(): void\n    {\n        \$c = \$GLOBALS['collector'] ?? null;\n        \$k = \$c === null ? -1 : (\\Closure::bind(function () { return array_sum(array_map(function (\$l) { return count(\$l->queries); }, \$this->loggers)); }, \$c, \\Symfony\\Bridge\\Doctrine\\DataCollector\\DoctrineDataCollector::class))();\n        \$GLOBALS['longest'] = max(\$GLOBALS['longest'] ?? 0, \$k);\n        \$GLOBALS['last'] = \$k;\n    }\n\n    private function indexPortion(\n", $s, $n); if ($n !== 1) { exit("no place\n"); }
$s = preg_replace('/^( *)(\$indexer->updateSearchIndex\(.*\);)$/m', '$1$2 $this->countList();', $s, -1, $n); echo "counted at $n places\n";
$s = str_replace("        parent::__construct();\n", "        parent::__construct();\n        \$GLOBALS['collector'] = func_get_args()[10] ?? null;\n        register_shutdown_function(static function () { if (isset(\$GLOBALS['longest'])) { fwrite(STDERR, \"LIST longest {\$GLOBALS['longest']}, at the end {\$GLOBALS['last']}\\n\"); } });\n", $s, $n); if ($n !== 1) { exit("no constructor\n"); }
file_put_contents($f, $s);
P
(cd "$C" && mkdir -p tests && patch -p1 -N < "$H/core-4.6.diff" | grep -v tests/) || no patch; cp "$F" "$O/new.php"; php "$O/count.php" "$F"; php -l "$F"; cp "$F" "$O/new-counted.php"
R="php bin/console exponential:reindex --processes=1"
echo "#### A: the change as it is"; must php bin/console cache:clear; must $R; php "$H/index.php" "$U" list > "$O/a.list"; php "$H/index.php" "$U" | cut -c1-60
echo "#### B: portions of ten, but the list is not emptied"; sed -i 's/^\( *\)\$this->queryCollector->reset();/\1;/' "$F"; php -l "$F"; must $R; php "$H/index.php" "$U" list > "$O/b.list"
echo "#### C: as before, portions of fifty and the list not emptied"; cp "$O/new-counted.php" "$F"; sed -i 's/if (\$this->queryCollector === null) {/if (true) {/; s/if (\$this->queryCollector !== null) {/if (false) {/' "$F"; php -l "$F"; must $R; php "$H/index.php" "$U" list > "$O/c.list"
echo "#### A without the counting"; cp "$O/new.php" "$F"; must $R; cmp "$O/a.list" "$O/c.list" && cmp "$O/b.list" "$O/c.list" && ok "the same index, $(wc -l < "$O/c.list") lines" || no "another index"
echo "RESULT $([ $bad = 0 ] && echo green || echo red)"; exit $bad
