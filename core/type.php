<?php // type.php <address>: a content type whose only required field is one line of text, as "identifier field"
require __DIR__ . '/con.php'; $d = con($argv[1]); $n = there($d, 'ibexa_content_type');
[$t, $f] = $n ? ['ibexa_content_type', 'ibexa_content_type_field_definition'] : ['ezcontentclass', 'ezcontentclass_attribute'];
$k = $n ? ['content_type_id', 'status'] : ['contentclass_id', 'version'];
$s = $n ? 'status' : 'version';
$best = [];
foreach ($d->query("SELECT id, identifier FROM $t WHERE $s=0") as $r) {
    $q = []; foreach ($d->query("SELECT identifier, data_type_string, is_required, is_searchable FROM $f WHERE {$k[0]}={$r['id']} AND {$k[1]}=0") as $a) { $q[] = $a; }
    $need = array_values(array_filter($q, fn ($a) => $a['is_required']));
    if (count($need) === 1 && $need[0]['is_searchable'] && in_array($need[0]['data_type_string'], ['ezstring', 'ibexa_string'], true)) { $best[$r['identifier']] = [count($q), $need[0]['identifier']]; }
}
if (isset($best['folder'])) { echo 'folder ' . $best['folder'][1]; exit; }
uasort($best, fn ($a, $b) => $a[0] <=> $b[0]); $i = array_key_first($best); echo $i . ' ' . ($best[$i][1] ?? '');
