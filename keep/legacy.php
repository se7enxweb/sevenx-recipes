<?php // legacy.php <file>: run in the Exponential folder; the kernel's two text parsers turn each input into the XML Exponential stores
error_reporting(E_ALL & ~E_DEPRECATED & ~E_USER_DEPRECATED & ~E_WARNING & ~E_NOTICE); require 'autoload.php'; $add = "<?php /* #?ini charset=\"utf-8\"?\n[CustomTagSettings]\n"; $own = ['callout' => ['variant', 'title'], 'summary_box' => ['title'], 'divider' => ['variant'], 'abbreviation' => ['title']]; $lib = strpos((string) file_get_contents('settings/content.ini'), '[callout]') !== false; // read from the file: the first use of the settings would put them into the cache
if (!$lib && !getenv('SECOND')) { // a kernel from before the library: the tags are set up as a project does it
    foreach ($own as $t => $a) { $add .= "AvailableCustomTags[]=$t\n"; } $add .= "IsInline[abbreviation]=true\n"; foreach ($own as $t => $a) { $add .= "[$t]\nCustomAttributes[]\n"; foreach ($a as $x) { $add .= "CustomAttributes[]=$x\n"; } } @mkdir('settings/override', 0777, true); if (is_file('settings/override/content.ini.append.php')) { echo "  an override file is there already\n"; exit(1); } file_put_contents('settings/override/content.ini.append.php', $add . "*/ ?>\n"); putenv('SECOND=1'); passthru(PHP_BINARY . ' ' . escapeshellarg(__FILE__) . ' ' . escapeshellarg($argv[1]), $c); exit($c);
}
if (!in_array('callout', (array) eZINI::instance('content.ini')->variable('CustomTagSettings', 'AvailableCustomTags'), true)) { echo "  the tags are still not known\n"; exit(1); }
echo '  kernel with library: ', class_exists('expCustomTagRegistry') ? 'yes' : 'no', "\n";
$oe = static fn ($t, $a, $in, $e = 'div') => "<$e type=\"custom\" class=\"ezoeItemCustomTag $t\" customattributes=\"$a\">$in</$e>"; $q = 'variant|tipattribute_separationtitle|A title'; $sx = '<custom name="callout" custom:variant="tip" custom:title="A title">Text inside</custom>';
$C = [
 'editor: block tag' => [1, $oe('callout', $q, '<p>Text inside</p>')],
 'editor: block tag after text in the same paragraph' => [1, '<p>Before ' . $oe('callout', $q, '<p>Text inside</p>') . ' after</p>'],
 'editor: block tag in a list item' => [1, '<ul><li>' . $oe('callout', $q, '<p>Text inside</p>') . '</li></ul>'],
 'editor: block tag in a table cell' => [1, '<table><tr><td>' . $oe('callout', $q, '<p>Text inside</p>') . '</td></tr></table>'],
 'editor: block tag in a block tag' => [1, $oe('summary_box', 'title|Outer', $oe('callout', $q, '<p>Text inside</p>'))],
 'editor: block tag without content' => [1, $oe('divider', 'variant|dashed', '<p></p>')],
 'editor: inline tag' => [1, '<p>Text with ' . $oe('abbreviation', 'title|What it means', 'CMS', 'span') . ' in it</p>'],
 'simple XML: block tag' => [0, $sx],
 'simple XML: block tag after text' => [0, "Before $sx after"],
 'simple XML: block tag without content' => [0, '<custom name="divider" custom:variant="dashed"></custom>'],
 'simple XML: inline tag' => [0, 'Text with <custom name="abbreviation" custom:title="What it means">CMS</custom> in it'],
 'imported without the marker: block tag' => [2, '<paragraph><custom name="callout" custom:variant="tip" custom:title="A title"><paragraph>Text inside</paragraph></custom></paragraph>'],
 'imported without the marker: block tag without content' => [2, '<paragraph><custom name="divider" custom:variant="dashed"/></paragraph>'],
];
$root = '<section xmlns:image="http://ez.no/namespaces/ezpublish3/image/" xmlns:xhtml="http://ez.no/namespaces/ezpublish3/xhtml/" xmlns:custom="http://ez.no/namespaces/ezpublish3/custom/">';
$out = []; foreach ($C as $n => [$e, $in]) { $m = []; try { if ($e === 2) { $x = '<?xml version="1.0" encoding="utf-8"?>' . $root . $in . '<paragraph>Another paragraph</paragraph></section>'; } else { $p = $e ? new eZOEInputParser(0, eZXMLInputParser::ERROR_ALL) : new eZSimplifiedXMLInputParser(0, 0, eZXMLInputParser::ERROR_ALL, true); $d = $p->process($in . ($e ? '<p>Another paragraph</p>' : "\n\nAnother paragraph")); $m = $p->Messages; $x = $d ? $d->saveXML() : ''; } } catch (Throwable $z) { $x = ''; $m[] = $z->getMessage(); } if ($m) { echo "  message, $n: ", implode(' | ', $m), "\n"; } if ($x === '') { echo "  Exponential stores nothing for: $n\n"; continue; } $out[$n] = $x; echo '  Exponential stores, ', $n, ': ', preg_replace('/\s+/', ' ', str_replace('http://ez.no/namespaces/ezpublish3/temporary/', 'TMP', preg_replace('/^.*?<section[^>]*>|\s*<\/section>\s*$/s', '', $x))), "\n"; }
file_put_contents($argv[1], json_encode($out)); exit(0);
