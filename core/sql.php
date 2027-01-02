<?php
// sql.php <statements separated by ;>: runs them on DATABASE_URL and prints the rows
$u = parse_url(getenv('DATABASE_URL'));
$db = strpos(getenv('DATABASE_URL'), 'sqlite') === 0 ? new PDO('sqlite:' . getenv('SQLITE_FILE'))
    : new PDO(($u['scheme'] === 'mysql' ? 'mysql' : 'pgsql') . ":host=$u[host];port=$u[port];dbname=" . trim($u['path'], '/'), $u['user'], $u['pass']);
$db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
foreach (array_filter(array_map('trim', explode(';', preg_replace('/^--.*$/m', '', $argv[1])))) as $sql) {
    $s = $db->query($sql);
    if ($s->columnCount()) {
        $rows = $s->fetchAll(PDO::FETCH_ASSOC);
        echo '   ', count($rows), " rows\n";
        foreach ($rows as $r) { echo '   ', json_encode($r), "\n"; }
    } else {
        echo '   ', $s->rowCount(), " changed: ", preg_replace('/\s+/', ' ', $sql), "\n";
    }
}
