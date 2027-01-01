<?php // open.php <address>: one role "Open" with state/assign and no limitation, one "Limited" with a Subtree limitation
require __DIR__ . '/con.php'; $d = con($argv[1]); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION); $p = $argv[2];
$one = fn ($q) => $d->query($q)->fetchColumn();
foreach (['Trial open', 'Trial limited'] as $n) { $d->exec("INSERT INTO {$p}role (is_new, name, value, version) VALUES (0, '$n', '', 0)"); $r = $one("SELECT MAX(id) FROM {$p}role"); $d->exec("INSERT INTO {$p}policy (function_name, module_name, original_id, role_id) VALUES ('assign', 'state', 0, $r)"); $i = $one("SELECT MAX(id) FROM {$p}policy");
    if ($n === 'Trial limited') { $d->exec("INSERT INTO {$p}policy_limitation (identifier, policy_id) VALUES ('Subtree', $i)"); $l = $one("SELECT MAX(id) FROM {$p}policy_limitation"); $d->exec("INSERT INTO {$p}policy_limitation_value (limitation_id, value) VALUES ($l, '/1/2/')"); } }
