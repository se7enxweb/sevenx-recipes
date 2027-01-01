<?php // tables.php <address>: which tables and keys of this release are there
require __DIR__ . '/con.php'; $d = con($argv[1]); $r = [];
$like = fn (string $w) => match ($d->getAttribute(PDO::ATTR_DRIVER_NAME)) {
    'sqlite' => "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE '$w'",
    'mysql' => "SELECT table_name FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name LIKE '$w'",
    default => "SELECT table_name FROM information_schema.tables WHERE table_schema=current_schema() AND table_name LIKE '$w'", };
$x = array_filter(['exp_language', 'exp_content_translation', 'exp_class_translation', 'exp_state_translation', 'exp_urlalias'], fn ($t) => there($d, $t)); $r[] = 'tables for more languages: ' . count($x) . ' of 5';
$x = $d->query($like('%migration%'))->fetchAll(PDO::FETCH_COLUMN); sort($x); $r[] = 'records of migrations: ' . ($x ? implode(' ', $x) : 'none');
foreach (['ibexa_site_data', 'ezsite_data'] as $t) { if (there($d, $t)) { $r[] = "$t names: " . implode(' ', $d->query("SELECT name FROM $t ORDER BY name")->fetchAll(PDO::FETCH_COLUMN)); } }
if ($d->getAttribute(PDO::ATTR_DRIVER_NAME) !== 'sqlite') { $r[] = 'keys of the bookmarks: ' . implode(' ', $d->query("SELECT constraint_name FROM information_schema.table_constraints WHERE constraint_type='FOREIGN KEY' AND table_name IN ('ibexa_content_bookmark','ezcontentbrowsebookmark')")->fetchAll(PDO::FETCH_COLUMN)); }
$g = there($d, 'ibexa_object_state_group') ? 'ibexa_object_state_group' : 'ezcobj_state_group';
$r[] = 'groups of states: ' . implode(' ', $d->query("SELECT identifier FROM $g ORDER BY id")->fetchAll(PDO::FETCH_COLUMN));
echo implode("\n   ", $r);
// with a file: the rows of every table, and what differs from the file of the call before
if (isset($argv[2])) {
    $drv = $d->getAttribute(PDO::ATTR_DRIVER_NAME); $now = [];
    $names = $d->query($drv === 'sqlite' ? "SELECT name FROM sqlite_master WHERE type='table'" : 'SELECT table_name FROM information_schema.tables WHERE table_schema=' . ($drv === 'mysql' ? 'DATABASE()' : 'current_schema()'))->fetchAll(PDO::FETCH_COLUMN);
    foreach ($names as $t) { $l = []; foreach ($d->query('SELECT * FROM ' . ($drv === 'mysql' ? "`$t`" : "\"$t\""), PDO::FETCH_ASSOC) as $x) { $l[] = json_encode($x, JSON_INVALID_UTF8_SUBSTITUTE); } sort($l); $now[$t] = $l; }
    if (is_file($argv[2])) { $was = json_decode(file_get_contents($argv[2]), true);
        foreach ($now + $was as $t => $_) { $n = $now[$t] ?? null; $w = $was[$t] ?? null; if ($n === $w) { continue; }
            echo "\n   changed: $t, rows ", $w === null ? 'no table' : count($w), ' -> ', $n === null ? 'no table' : count($n);
            foreach (array_slice(array_diff($w ?? [], $n ?? []), 0, 2) as $x) { echo "\n      - ", substr($x, 0, 200); } foreach (array_slice(array_diff($n ?? [], $w ?? []), 0, 2) as $x) { echo "\n      + ", substr($x, 0, 200); } } }
    file_put_contents($argv[2], json_encode($now));
}
