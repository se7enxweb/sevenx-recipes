<?php // daily.php <address> <file of item.php>: what became of every item, apart for those with and without an error; second use: daily.php <address> index <file>
require __DIR__ . '/con.php'; $d = con($argv[1]); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$new = there($d, 'ibexa_content');
[$c, $t, $f, $l, $u] = $new ? ['ibexa_content', 'ibexa_content_tree', 'ibexa_content_field', 'ibexa_search_object_word_link', 'ibexa_url_alias_ml'] : ['ezcontentobject', 'ezcontentobject_tree', 'ezcontentobject_attribute', 'ezsearch_object_word_link', 'ezurlalias_ml'];
$row = function (string $q, array $p) use ($d) { $s = $d->prepare($q); $s->execute($p); return $s->fetch(PDO::FETCH_NUM) ?: [null, null]; };
$indexOnly = $argv[2] === 'index'; $lines = array_filter(array_map('trim', file($argv[$indexOnly ? 3 : 2])));
if (!$lines) { echo "WRONG: no item at all\n"; exit(1); }
$sum = []; $errors = []; $late = 0; $bad = 0;
foreach ($lines as $line) {
    $j = json_decode($line, true); if (!is_array($j)) { echo 'WRONG: no answer of an item: ', substr($line, 0, 200), "\n"; $bad = 1; continue; }
    $late += (int) $j['late']; if ($j['error']) { $errors[$j['step'] . ': ' . $j['error']] = ($errors[$j['step'] . ': ' . $j['error']] ?? 0) + 1; }
    [$id, $status] = $row("SELECT id, status FROM $c WHERE remote_id = ?", [$j['remote']]);
    [$node] = $row("SELECT node_id FROM $t WHERE contentobject_id = ?", [(int) $id]);
    [$fields] = $row("SELECT COUNT(*) FROM $f WHERE contentobject_id = ? AND data_text LIKE 'Harbor report%'", [(int) $id]);
    [$links] = $row("SELECT COUNT(*) FROM $l WHERE contentobject_id = ?", [(int) $id]);
    [$alias] = $row("SELECT COUNT(*) FROM $u WHERE action = ?", ['eznode:' . (int) $node]);
    $state = $id === null ? 'not there' : ((int) $status === 1 ? 'published' : 'draft') . ($node ? ', location' : ', no location') . ($fields ? ', fields' : ', no fields') . ($alias ? ', address' : ', no address') . ($links ? ', in the index' : ', NOT in the index');
    $key = ($j['error'] ? 'with an error' : 'without an error') . ' | ' . $state; $sum[$key] = ($sum[$key] ?? 0) + 1;
}
ksort($sum); foreach ($sum as $k => $n) { echo "   $n $k\n"; } foreach ($errors as $k => $n) { echo "   error $n x $k\n"; } echo "   items ", count($lines), ", started late $late\n";
exit($bad || ($indexOnly && preg_grep('/NOT in the index/', array_keys($sum))) ? 1 : 0);
