<?php // the pictures of the content in the sizes of the Exponential kernel
require 'autoload.php'; $script = eZScript::instance(['description' => 'sizes', 'use-session' => false, 'use-modules' => false, 'use-extensions' => true]); $script->startup(); $script->initialize();
$ini = eZINI::instance('image.ini'); echo '   ImageMagick in the kernel: ', $ini->variable('ImageMagick', 'IsEnabled'), "\n";
$rows = eZDB::instance()->arrayQuery("SELECT a.id, a.version FROM ezcontentobject_attribute a JOIN ezcontentobject o ON o.id = a.contentobject_id AND o.current_version = a.version WHERE a.data_type_string = 'ezimage' AND a.data_text LIKE '%is_valid=\"1\"%' AND o.status = 1 ORDER BY a.id", ['limit' => 5]);
$ok = $ko = 0; foreach ($rows as $r) { $h = eZContentObjectAttribute::fetch($r['id'], $r['version'])->content(); foreach (['small', 'large'] as $n) { $a = $h->hasAttribute($n) ? $h->attribute($n) : null; $f = is_array($a) ? $a['url'] : ''; $s = $f && is_file($f) ? getimagesize($f) : false; $s ? ++$ok : ++$ko; echo "   attribute {$r['id']}, $n: ", $s ? "{$s[0]} x {$s[1]}" : "no file ($f)", "\n"; } }
echo "   kernel: $ok made, $ko not\n"; $script->shutdown($ok > 0 && $ko === 0 ? 0 : 1);
