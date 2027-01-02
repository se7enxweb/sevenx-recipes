<?php // index.php <address>: published content items that the search index does not have
require __DIR__ . '/con.php'; $d = con($argv[1]); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$n = there($d, 'ibexa_content'); $c = $n ? 'ibexa_content' : 'ezcontentobject'; $l = $n ? 'ibexa_search_object_word_link' : 'ezsearch_object_word_link';
$row = $d->query("SELECT * FROM $l LIMIT 1")->fetch(PDO::FETCH_ASSOC) ?: [];
$col = null; foreach (['contentobject_id', 'content_id'] as $x) { if (array_key_exists($x, $row)) { $col = $x; } }
if ($col === null) { echo "the index is empty: ", implode(' ', array_keys($row)), "\n"; exit(1); }
$all = $d->query("SELECT id FROM $c WHERE status=1 ORDER BY id")->fetchAll(PDO::FETCH_COLUMN);
$has = $d->query("SELECT DISTINCT $col FROM $l")->fetchAll(PDO::FETCH_COLUMN);
$miss = array_diff($all, $has);
echo 'published ', count($all), ', in the index ', count(array_intersect($all, $has)), ', words ', $d->query("SELECT COUNT(*) FROM $l")->fetchColumn(), ', missing ', implode(',', array_slice($miss, 0, 40)) ?: 'none', "\n";
