<?php // db.php tables|records: what the database of DATABASE_URL holds, read without the packages of the project
$u = parse_url(getenv('PROBE_URL')); $s = $u['scheme'];
if ($s === 'sqlite') { $p = new PDO('sqlite:' . $u['path']); $l = "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"; $q = '"'; }
elseif ($s === 'mysql') { $p = new PDO("mysql:host={$u['host']};port={$u['port']};dbname=" . ltrim($u['path'], '/') . ';charset=utf8mb4', $u['user'], $u['pass']); $l = 'SHOW TABLES'; $q = '`'; }
else { $p = new PDO("pgsql:host={$u['host']};port={$u['port']};dbname=" . ltrim($u['path'], '/'), $u['user'], $u['pass']); $l = "SELECT tablename FROM pg_tables WHERE schemaname='public'"; $q = '"'; }
$p->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION); $t = $p->query($l)->fetchAll(PDO::FETCH_COLUMN); sort($t); $o = [];
foreach ($t as $n) {
    $r = str_contains($n, 'migration_versions');
    if ($r !== ($argv[1] === 'records')) { continue; }
    $rows = array_map(static fn (array $a): string => serialize(array_map(static fn ($v) => is_resource($v) ? stream_get_contents($v) : (string)$v, $a)), $p->query("SELECT * FROM $q$n$q")->fetchAll(PDO::FETCH_NUM));
    sort($rows);
    if ($r) { foreach ($rows as $x) { $x = unserialize($x); $x[1] = substr($x[1], 0, 19); echo $n, ' | ', implode(' | ', $x), "\n"; } if (!$rows) { echo $n, " | empty\n"; } }
    else { echo $n, ' ', count($rows), ' ', md5(implode("\n", $rows)), "\n"; }
}
