<?php // samples.php <autoload> <RichText validator class> <schema levels>: the 12 samples through the converter of this line; then the exported file's name with a real call
require $argv[1]; error_reporting(E_ALL & ~E_DEPRECATED & ~E_USER_DEPRECATED);
$e = static function ($t) { return '<emphasis role="strong">' . $t   . '</emphasis>'; }; $l = '<link xlink:href="ezurl://1" xlink:show="none">two</link>'; $C = [ // stored => how the first paragraph has to look (null: only the number of paragraphs counts)
 'space between two bold words' => ['<paragraph><strong>one</strong> <strong>two</strong></paragraph>', '<para>' . $e('one') . ' ' . $e('two') . '</para>', 2],
 'line break between two bold words' => ["<paragraph><strong>one</strong>\n<strong>two</strong></paragraph>", '<para>' . $e('one') . "\n" . $e('two') . '</para>', 2],
 'space, then more text' => ['<paragraph><strong>one</strong> <emphasize>two</emphasize> more</paragraph>', '<para>' . $e('one') . ' <emphasis>two</emphasis> more</para>', 2],
 'link and bold word' => ['<paragraph><link url_id="1">two</link> <strong>one</strong></paragraph>', '<para>' . $l . ' ' . $e('one') . '</para>', 2],
 'space at the edge in a bold word' => ['<paragraph><strong>one </strong><emphasize>two</emphasize></paragraph>', '<para>' . $e('one ') . '<emphasis>two</emphasis></para>', 2],
 'edge in nested tags' => ['<paragraph><strong>one</strong><emphasize> <strong>two</strong></emphasize></paragraph>', '<para>' . $e('one') . '<emphasis> ' . $e('two') . '</emphasis></para>', 2],
 'no space in the text' => ['<paragraph><strong>one</strong><emphasize>two</emphasize></paragraph>', '<para>' . $e('one') . '<emphasis>two</emphasis></para>', 2],
 'code text' => ["<paragraph>\n  <literal>one\n    two  <strong>three</strong></literal>\n</paragraph>", null, 1],
 'code text only' => ["<paragraph xmlns:tmp=\"http://ez.no/namespaces/ezpublish3/temporary/\"><literal>one\n    two  </literal></paragraph>", null, 1],
 'white space between blocks' => ["\n  <paragraph>one</paragraph>\n\n  <paragraph>\n    <ul>\n      <li>\n        <paragraph>two</paragraph>\n      </li>\n    </ul>\n  </paragraph>\n", null, 3],
 'table with white space' => ["<paragraph>\n  <table>\n    <tr>\n      <td>\n        <paragraph>one</paragraph>\n      </td>\n    </tr>\n  </table>\n</paragraph>\n", null, 2],
 'bold word next to a list' => ['<paragraph><strong>one</strong> <ul><li><paragraph>two</paragraph></li></ul></paragraph>', null, 3],
];
$root = '<?xml version="1.0" encoding="utf-8"?><section xmlns:image="http://ez.no/namespaces/ezpublish3/image/" xmlns:xhtml="http://ez.no/namespaces/ezpublish3/xhtml/" xmlns:custom="http://ez.no/namespaces/ezpublish3/custom/">';

use eZ\Publish\Core\FieldType\XmlText\Converter\{RichText, SpaceBetweenWords};
$V = $argv[2]; $schema = dirname((new ReflectionClass($V))->getFileName(), (int) $argv[3]) . $argv[4]; $v = new $V([$schema]); $bad = 0;
foreach ($C as $n => [$s, $want, $paras]) {
    $d = new DOMDocument(); (new SpaceBetweenWords())->load($root . $s . '<paragraph>Another paragraph</paragraph></section>', $d); $x = (new RichText(null, null, $v))->convert($d);
    $q = new DOMDocument(); $q->loadXML($x); $np = $blank = 0; foreach ($q->getElementsByTagName('para') as $p) { ++$np; $blank += trim($p->textContent) === '' ? 1 : 0; }
    $ok = ($want === null || strpos($x, $want) !== false) && $blank === 0 && $np === $paras; $bad += $ok ? 0 : 1; echo $ok ? '  good  ' : '  WRONG ', $n, $ok ? '' : ': ' . $x, "\n";
}
echo 'SAMPLES ', count($C) - $bad, ' of ', count($C), "\n";
$K = 'EzSystems\EzPlatformXmlTextFieldTypeBundle\Command\ConvertXmlTextToRichTextCommand'; $r = new ReflectionClass($K); $o = $r->newInstanceWithoutConstructor(); $t = sys_get_temp_dir() . '/exp-' . getmypid(); mkdir($t);
foreach (['exportDir' => $t, 'exportDirFilter' => ['error']] as $a => $b) { $p = $r->getProperty($a); $p->setAccessible(true); $p->setValue($o, $b); }
$dep = []; set_error_handler(static function ($no, $m) use (&$dep) { $dep[] = $m; return true; }, E_ALL); error_reporting(E_ALL);
$m = $r->getMethod('dumpOnErrors'); $m->setAccessible(true); $m->invoke($o, ['error' => [['message' => 'A fault', 'context' => []]]], '<section><paragraph>x</paragraph></section>', 12, 34, 5, 'eng-GB');
$f = array_values(array_diff(scandir($t), ['.', '..'])); $good = $f === ['ezxmltext_12_34_5_eng-GB.log', 'ezxmltext_12_34_5_eng-GB.xml']; echo 'EXPORT ', $good ? 'good' : 'WRONG', ': ', implode(', ', $f), ' | notices at the call: ', implode('; ', $dep) ?: 'none', "\n"; exit($bad || !$good ? 1 : 0);
