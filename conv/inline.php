<?php // inline.php create|state|check|page <file> [before|after]
require getcwd() . '/vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv(getcwd() . '/.env'); error_reporting(E_ALL & ~E_DEPRECATED & ~E_USER_DEPRECATED);
$k = new App\Kernel($_SERVER['APP_ENV'], (bool) $_SERVER['APP_DEBUG']); $k->boot(); $c = $k->getContainer(); $repo = $c->get('ibexa.api.repository'); $db = $c->get('doctrine')->getConnection(); $T = 'ibexa_content_field';
$w = static fn ($x) => '<?xml version="1.0" encoding="UTF-8"?>' . "\n" . '<section xmlns="http://docbook.org/ns/docbook" xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:ezxhtml="http://ez.no/xmlns/ezpublish/docbook/xhtml" xmlns:ezcustom="http://ez.no/xmlns/ezpublish/docbook/custom" version="5.0-variant ezpublish-1.0">' . $x . "</section>\n";
$conf = static fn ($v) => '<ezconfig>' . implode('', array_map(static fn ($a, $b) => "<ezvalue key=\"$a\">$b</ezvalue>", array_keys($v), $v)) . '</ezconfig>';
$in = static fn ($n, $x, $v) => "<eztemplateinline name=\"$n\"><ezcontent>$x</ezcontent>" . $conf($v) . '</eztemplateinline>'; $co = ['variant' => 'tip', 'title' => 'A title']; $ab = ['title' => 'Full name'];
$C = [ // stored => expected
 'block' => ['<para>Text before ' . $in('callout', '<para>Text inside</para>', $co) . ' text after</para>', '<para>Text before </para><eztemplate name="callout"><ezcontent><para>Text inside</para></ezcontent>' . $conf($co) . '</eztemplate><para> text after</para>'],
 'inline' => ['<para>Text before ' . $in('test_term', '<para>Text inside</para>', $ab) . ' text after</para>', '<para>Text before ' . $in('test_term', 'Text inside', $ab) . ' text after</para>'],
 'unknown' => ['<para>Text before ' . $in('not_defined_here', '<para>Text inside</para>', $ab) . ' text after</para>', null],
 'plain' => ['<para>Text before text after</para>', null],
];
$rows = static fn ($id) => $db->fetchAllAssociative("SELECT version, data_type_string, data_text FROM $T WHERE contentobject_id = ? AND data_type_string LIKE '%richtext' ORDER BY version", [$id]);
if ($argv[1] === 'create') {
    $p = $db->getParams(); echo '  environment ', $_SERVER['APP_ENV'], ', debug ', (int) $_SERVER['APP_DEBUG'], ', database ', $p['driver'] ?? '?', ' ', str_replace(getcwd(), '.', $p['path'] ?? $p['dbname'] ?? '?'), "\n";
    $r = $repo; $r->getPermissionResolver()->setCurrentUserReference($r->getUserService()->loadUserByLogin('admin')); $ts = $r->getContentTypeService(); $cs = $r->getContentService();
    $s = $ts->newContentTypeCreateStruct('inline_tag_test'); $s->mainLanguageCode = 'eng-GB'; $s->names = ['eng-GB' => 'Inline tag test']; $s->nameSchema = $s->urlAliasSchema = '<title>'; $i = 0;
    foreach (['title' => 'ibexa_string', 'body' => 'ibexa_richtext'] as $n => $t) { $d = $ts->newFieldDefinitionCreateStruct($n, $t); $d->position = ++$i; $d->names = ['eng-GB' => $n]; $s->addFieldDefinition($d); }
    $ts->publishContentTypeDraft($ts->createContentType($s, [$ts->loadContentTypeGroupByIdentifier('Content')])); $ids = [];
    foreach ($C as $n => $x) { $s = $cs->newContentCreateStruct($ts->loadContentTypeByIdentifier('inline_tag_test'), 'eng-GB'); $s->setField('title', "Inline tag $n"); $s->setField('body', $w('<para>x</para>')); $v = $cs->publishVersion($cs->createContent($s, [$r->getLocationService()->newLocationCreateStruct(2)])->getVersionInfo()); $cs->createContentDraft($v->contentInfo); $u = $db->executeStatement("UPDATE $T SET data_text = ? WHERE contentobject_id = ? AND data_type_string LIKE '%richtext'", [$w($x[0]), $v->id]); if ($u !== 2) { echo "  $n: $u rows written\n"; exit(1); } $ids[$n] = [$v->id, $r->getURLAliasService()->reverseLookup($r->getLocationService()->loadLocation($v->contentInfo->mainLocationId))->path]; }
    file_put_contents($argv[2], json_encode($ids)); echo '  stored: ', count($ids), " items, each with a published version and a draft\n"; exit;
}
$ids = json_decode(file_get_contents($argv[2]), true); $bad = 0;
if ($argv[1] === 'state') { foreach ($ids as $n => $x) { echo $n, ' ', json_encode($rows($x[0])), "\n"; } exit; }
if ($argv[1] === 'check') { foreach ($ids as $n => $x) { $r = $rows($x[0]); $want = $w($C[$n][1] ?? $C[$n][0]); $good = count($r) === 2; foreach ($r as $q) { $good = $good && $q['data_text'] === $want && $q['data_type_string'] === 'ibexa_richtext'; } echo $good ? '  good  ' : '  WRONG ', $n, $good ? '' : ' ' . json_encode($r), "\n"; $bad += $good ? 0 : 1; } exit($bad ? 1 : 0); }
foreach ($ids as $n => $x) { $h = @file_get_contents('http://127.0.0.1:8080' . $x[1], false, stream_context_create(['http' => ['ignore_errors' => true, 'timeout' => 120]])); preg_match('#HTTP/\S+ (\d+)#', $http_response_header[0] ?? '', $m); $b = preg_match('#<main>(.*?)</main>#s', (string) $h, $q) ? trim(preg_replace('/\s+/', ' ', $q[1])) : 'no text part'; $t = trim(preg_replace('/\s+/', ' ', strip_tags($b)));
    $d = new DOMDocument(); @$d->loadHTML('<?xml encoding="UTF-8">' . $b); $xp = new DOMXPath($d); $inP = $xp->query('//p[contains(., "Text before") and contains(., "Text inside")]')->length; $good = ($m[1] ?? '') === '200' && substr_count($t, 'Text before') === 1 && substr_count($t, 'text after') === 1 && ($n === 'plain' || $n === 'unknown' || substr_count($t, 'Text inside') === 1) && ($n !== 'block' || ($inP === 0 && strpos($t, 'A title') !== false)) && ($n !== 'inline' || ($inP === 1 && strpos($b, '<dfn title="Full name">Text inside</dfn>') !== false));
    echo $good ? '  good  ' : '  WRONG ', $n, ' HTTP ', $m[1] ?? '?', ': ', substr($b, 0, 700), "\n"; $bad += $good ? 0 : 1; }
exit($bad ? 1 : 0);
