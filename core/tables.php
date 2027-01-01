<?php // tables.php <address>: which tables and keys of this release are there
require __DIR__ . '/con.php'; $d = con($argv[1]); $r = [];
$like = fn (string $w) => match ($d->getAttribute(PDO::ATTR_DRIVER_NAME)) {
    'sqlite' => "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE '$w'",
    'mysql' => "SELECT table_name FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name LIKE '$w'",
    default => "SELECT table_name FROM information_schema.tables WHERE table_schema=current_schema() AND table_name LIKE '$w'", };
foreach (['%extra_language%', '%extra_lang%', '%site_data', '%migration%'] as $w) { $x = $d->query($like($w))->fetchAll(PDO::FETCH_COLUMN); sort($x); $r[] = "$w: " . ($x ? implode(' ', $x) : 'none'); }
foreach (['ibexa_site_data', 'ezsite_data'] as $t) { if (there($d, $t)) { $r[] = "$t names: " . implode(' ', $d->query("SELECT name FROM $t ORDER BY name")->fetchAll(PDO::FETCH_COLUMN)); } }
if ($d->getAttribute(PDO::ATTR_DRIVER_NAME) !== 'sqlite') { $r[] = 'keys of the bookmarks: ' . implode(' ', $d->query("SELECT constraint_name FROM information_schema.table_constraints WHERE constraint_type='FOREIGN KEY' AND table_name IN ('ibexa_content_bookmark','ezcontentbrowsebookmark')")->fetchAll(PDO::FETCH_COLUMN)); }
echo implode(' | ', $r);
