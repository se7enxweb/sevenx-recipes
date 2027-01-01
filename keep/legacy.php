<?php // legacy.php <file>: run in the Exponential folder; the kernel's two text parsers turn each input into the XML Exponential stores
error_reporting(E_ALL & ~E_DEPRECATED & ~E_USER_DEPRECATED & ~E_WARNING & ~E_NOTICE); require 'autoload.php'; $ini = eZINI::instance('content.ini'); $all = (array) $ini->variable('CustomTagSettings', 'AvailableCustomTags');
foreach (['pull_quote', 'divider', 'defined_term'] as $t) { echo "  kernel knows $t: ", in_array($t, $all, true) ? 'yes' : 'no', "\n"; }
$oe = static fn ($t, $a, $in, $e = 'div') => "<$e type=\"custom\" class=\"ezoeItemCustomTag $t\" customattributes=\"$a\">$in</$e>"; $q = 'author|An authorattribute_separationalignment|start';
$C = [
 'editor: block tag' => [1, $oe('pull_quote', $q, '<p>Text inside</p>')],
 'editor: block tag after text in the same paragraph' => [1, '<p>Before ' . $oe('pull_quote', $q, '<p>Text inside</p>') . ' after</p>'],
 'editor: block tag in a list item' => [1, '<ul><li>' . $oe('pull_quote', $q, '<p>Text inside</p>') . '</li></ul>'],
 'editor: block tag in a table cell' => [1, '<table><tr><td>' . $oe('pull_quote', $q, '<p>Text inside</p>') . '</td></tr></table>'],
 'editor: block tag in a block tag' => [1, $oe('callout', 'title|A title', $oe('pull_quote', $q, '<p>Text inside</p>'))],
 'editor: block tag without content' => [1, $oe('divider', 'style|line', '<p>divider</p>')],
 'editor: inline tag' => [1, '<p>Text with ' . $oe('defined_term', 'term|What it means', 'a term', 'span') . ' in it</p>'],
 'simple XML: block tag' => [0, '<custom name="pull_quote" custom:author="An author" custom:alignment="start">Text inside</custom>'],
 'simple XML: block tag after text' => [0, 'Before <custom name="pull_quote" custom:author="An author" custom:alignment="start">Text inside</custom> after'],
 'simple XML: block tag without content' => [0, '<custom name="divider" custom:style="line"></custom>'],
 'simple XML: inline tag' => [0, 'Text with <custom name="defined_term" custom:term="What it means">a term</custom> in it'],
];
$out = []; foreach ($C as $n => [$e, $in]) { try { $p = $e ? new eZOEInputParser() : new eZSimplifiedXMLInputParser(0, false, 0, true); $d = $p->process($in . ($e ? '<p>Another paragraph</p>' : "\n\nAnother paragraph")); $x = $d ? $d->saveXML() : ''; } catch (Throwable $z) { $x = ''; echo '  ', $z->getMessage(), "\n"; } if ($x === '') { echo "  Exponential stores nothing for: $n\n"; continue; } $out[$n] = $x; echo '  Exponential stores, ', $n, ': ', preg_replace('/^.*?<section[^>]*>|\s*<\/section>\s*$/s', '', $x), "\n"; }
file_put_contents($argv[1], json_encode($out)); exit(0);
