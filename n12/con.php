<?php // con.php: connection and names of the tables, from the address of the database
function con(string $u): PDO {
    if (str_starts_with($u, 'sqlite')) { return new PDO('sqlite:' . getcwd() . '/var/data.db'); }
    $p = parse_url($u);
    return new PDO(($p['scheme'] === 'mysql' ? 'mysql' : 'pgsql') . ":host={$p['host']};port={$p['port']};dbname=" . ltrim($p['path'], '/'), $p['user'], $p['pass']);
}
function there(PDO $d, string $t): bool { try { return $d->query("SELECT COUNT(*) FROM $t") !== false; } catch (PDOException) { return false; } }
