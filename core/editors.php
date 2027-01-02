<?php // editors.php <address> <outputs...>: is the content that was reported as published there, complete and in the index?
require __DIR__ . '/con.php'; $d = con($argv[1]); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$n = there($d, 'ibexa_content'); [$c, $t, $f, $l] = $n ? ['ibexa_content', 'ibexa_content_tree', 'ibexa_content_field', 'ibexa_search_object_word_link'] : ['ezcontentobject', 'ezcontentobject_tree', 'ezcontentobject_attribute', 'ezsearch_object_word_link'];
$ids = []; foreach (array_slice($argv, 2) as $file) { $j = json_decode((string) @file_get_contents($file), true); if (!$j) { echo "   no output of an editor: ", substr((string) @file_get_contents($file), 0, 300), "\n"; continue; } echo "   editor {$j['who']}: reported as published ", count($j['done']), ', errors ', json_encode($j['errors']), "\n"; array_push($ids, ...$j['done']); }
$col = fn ($t) => array_key_exists('contentobject_id', $d->query("SELECT * FROM $t LIMIT 1")->fetch(PDO::FETCH_ASSOC) ?: []) ? 'contentobject_id' : 'content_id';
$in = implode(',', $ids ?: [0]); $one = fn ($q) => (int) $d->query($q)->fetchColumn();
echo '   in the database: published ', $one("SELECT COUNT(*) FROM $c WHERE status=1 AND id IN ($in)"), ', with a location ', $one("SELECT COUNT(DISTINCT {$col($t)}) FROM $t WHERE {$col($t)} IN ($in)"), ', with fields ', $one("SELECT COUNT(DISTINCT {$col($f)}) FROM $f WHERE {$col($f)} IN ($in)"), ', in the search index ', $one("SELECT COUNT(DISTINCT {$col($l)}) FROM $l WHERE {$col($l)} IN ($in)"), ' of ', count($ids), "\n";
echo '   items of the editors in any state: ', $one("SELECT COUNT(*) FROM $c WHERE remote_id LIKE 'editor-%'"), ', published ', $one("SELECT COUNT(*) FROM $c WHERE remote_id LIKE 'editor-%' AND status=1"), "\n";
// the items whose publishing ended with an error: what of them is there?
$like = []; foreach (array_slice($argv, 2) as $file) { $like[] = "remote_id LIKE 'editor-" . basename($file) . "-%'"; }
$all = $d->query("SELECT id, status, current_version FROM $c WHERE " . implode(' OR ', $like))->fetchAll(PDO::FETCH_ASSOC); $bad = array_values(array_filter($all, fn ($r) => !in_array((int) $r['id'], $ids, true)));
echo '   items there without having been reported as published: ', count($bad), "\n";
if ($bad) {
    $b = implode(',', array_column($bad, 'id')); $ver = $n ? 'ibexa_content_version' : 'ezcontentobject_version'; $nm = $n ? 'ibexa_content_name' : 'ezcontentobject_name'; $ua = $n ? 'ibexa_url_alias_ml' : 'ezurlalias_ml';
    $has = fn ($t, $w = '') => $one("SELECT COUNT(DISTINCT {$col($t)}) FROM $t WHERE {$col($t)} IN ($b)$w");
    $nodes = $d->query("SELECT node_id FROM $t WHERE {$col($t)} IN ($b)")->fetchAll(PDO::FETCH_COLUMN); $acts = implode(',', array_map(fn ($x) => "'eznode:$x'", $nodes ?: [0]));
    echo '      content published ', $one("SELECT COUNT(*) FROM $c WHERE id IN ($b) AND status=1"), ', version published ', $has($ver, ' AND status=1'), ', version still a draft ', $has($ver, ' AND status=0'), ', name ', $has($nm), ', location ', $has($t), ', fields ', $has($f), ', address ', $one("SELECT COUNT(DISTINCT action) FROM $ua WHERE action IN ($acts)"), ', in the search index ', $has($l), "\n";
}
