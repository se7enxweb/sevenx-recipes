<?php // dump.php <address>: definition, number of rows and hash of the rows of every table, one line each
require __DIR__ . '/con.php'; $d = con($argv[1]); $v = $d->getAttribute(PDO::ATTR_DRIVER_NAME); $all = fn ($q) => $d->query($q)->fetchAll(PDO::FETCH_NUM);
$names = array_column($all($v === 'sqlite' ? "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'" : 'SELECT table_name FROM information_schema.tables WHERE table_schema=' . ($v === 'mysql' ? 'DATABASE()' : 'current_schema()')), 0); sort($names);
foreach ($names as $t) {
    $def = match ($v) { 'sqlite' => $all("SELECT sql FROM sqlite_master WHERE tbl_name='$t' ORDER BY name"), 'mysql' => preg_replace('/ AUTO_INCREMENT=\d+/', '', $all("SHOW CREATE TABLE `$t`")[0][1]),
        default => [$all("SELECT column_name, data_type, character_maximum_length, is_nullable, column_default FROM information_schema.columns WHERE table_schema=current_schema() AND table_name='$t' ORDER BY column_name"), $all("SELECT indexdef FROM pg_indexes WHERE tablename='$t' ORDER BY 1"), $all("SELECT conname, pg_get_constraintdef(oid) FROM pg_constraint WHERE conrelid='\"$t\"'::regclass ORDER BY 1")] };
    $l = []; foreach ($d->query('SELECT * FROM ' . ($v === 'mysql' ? "`$t`" : "\"$t\""), PDO::FETCH_ASSOC) as $x) { $l[] = json_encode($x, JSON_INVALID_UTF8_SUBSTITUTE); } sort($l);
    echo "$t definition ", substr(md5(json_encode($def)), 0, 10), ' rows ', count($l), ' ', substr(md5(json_encode($l)), 0, 10), "\n";
}
