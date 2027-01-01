<?php // pol.php <address>: the policies of the two roles in the database
require __DIR__ . '/con.php'; $d = con($argv[1]);
foreach ($d->query("SELECT r.id AS rid, r.name, r.version, p.id, p.module_name, p.function_name FROM ezrole r JOIN ezpolicy p ON p.role_id=r.id WHERE r.name LIKE 'Trial %' ORDER BY r.name, p.module_name")->fetchAll(PDO::FETCH_ASSOC) as $p) {
    $l = []; foreach ($d->query("SELECT l.identifier, v.value FROM ezpolicy_limitation l LEFT JOIN ezpolicy_limitation_value v ON v.limitation_id=l.id WHERE l.policy_id={$p['id']}") as $x) { $l[] = $x['identifier'] . '=' . $x['value']; }
    echo "   stored: {$p['name']} ({$p['rid']}, version {$p['version']}): {$p['module_name']}/{$p['function_name']} ", implode(', ', $l) ?: 'without a limitation', "\n"; }
