<?php // index.php <address>: published content items that the search index does not have
require __DIR__ . '/con.php'; $d = con($argv[1]); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$n = there($d, 'ibexa_content'); $c = $n ? 'ibexa_content' : 'ezcontentobject'; $l = $n ? 'ibexa_search_object_word_link' : 'ezsearch_object_word_link';
$row = $d->query("SELECT * FROM $l LIMIT 1")->fetch(PDO::FETCH_ASSOC) ?: [];
$col = null; foreach (['contentobject_id', 'content_id'] as $x) { if (array_key_exists($x, $row)) { $col = $x; } }
if ($col === null) { echo "the index is empty: ", implode(' ', array_keys($row)), "\n"; exit(1); }
$all = $d->query("SELECT id FROM $c WHERE status=1 ORDER BY id")->fetchAll(PDO::FETCH_COLUMN);
$has = $d->query("SELECT DISTINCT $col FROM $l")->fetchAll(PDO::FETCH_COLUMN);
$miss = array_diff($all, $has);
if (($argv[2] ?? '') === 'list') { $w = $n ? 'ibexa_search_word' : 'ezsearch_word'; foreach ($d->query("SELECT l.$col c, w.word w, COUNT(*) k FROM $l l JOIN $w w ON w.id=l.word_id GROUP BY l.$col, w.word ORDER BY l.$col, w.word") as $r) { echo $r['c'], ' ', $r['w'], ' ', $r['k'], "\n"; } exit; }
if (($argv[2] ?? '') === 'types') { $t = $n ? 'ibexa_content_type' : 'ezcontentclass'; $k = $n ? 'content_type_id' : 'contentclass_id'; $f = $n ? 'ibexa_content_type_field_definition' : 'ezcontentclass_attribute'; $sv = $n ? 'status' : 'version';
    foreach ($d->query("SELECT t.identifier i, COUNT(*) k, (SELECT COUNT(*) FROM $f a WHERE a.$k=t.id AND a.$sv=0 AND a.is_searchable=1) s FROM $c c JOIN $t t ON t.id=c.$k AND t.$sv=0 WHERE c.status=1 AND c.id NOT IN (SELECT $col FROM $l) GROUP BY t.id, t.identifier") as $r) { echo "   {$r['i']}: {$r['k']} items, searchable fields {$r['s']}\n"; } exit; }
echo 'published ', count($all), ', in the index ', count(array_intersect($all, $has)), ', words ', $d->query("SELECT COUNT(*) FROM $l")->fetchColumn(), ', missing ', implode(',', array_slice($miss, 0, 40)) ?: 'none', "\n";
