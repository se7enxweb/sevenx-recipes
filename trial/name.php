<?php // name.php [new name]: shows or sets the identifier of the lock group
$u = parse_url(getenv('PROBE_URL')); $t = strtok($u['scheme'], '+'); $d = ltrim($u['path'], '/');
$p = $t === 'sqlite' ? new PDO('sqlite:/' . $d) : new PDO(($t === 'mysql' ? 'mysql' : 'pgsql') . ":host={$u['host']};port={$u['port']};dbname=$d", $u['user'], $u['pass']);
$p->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
if (isset($argv[1])) { $q = $p->prepare("UPDATE ibexa_object_state_group SET identifier = ? WHERE identifier IN ('ez_lock', 'ibexa_lock')"); $q->execute([$argv[1]]); exit; }
foreach ($p->query('SELECT identifier FROM ibexa_object_state_group') as $r) { echo $r[0], ' '; }
