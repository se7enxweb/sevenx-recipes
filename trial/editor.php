<?php // editor.php <name> <number> <start time>: one editor publishes own content, one item after the other; prints what the platform said
use App\Kernel; use Symfony\Component\Dotenv\Dotenv;
require getcwd() . '/vendor/autoload.php'; (new Dotenv())->bootEnv(getcwd() . '/.env');
[, $who, $n, $at] = $argv; $k = new Kernel((string) $_SERVER['APP_ENV'], false); $k->boot(); $c = $k->getContainer(); $r = null; foreach (['ibexa.api.repository', 'ezpublish.api.repository', 'Ibexa\\Contracts\\Core\\Repository\\Repository'] as $id) { if ($r === null && $c->has($id)) { $r = $c->get($id); } } if ($r === null) { fwrite(STDERR, 'no repository service'); exit(1); }
$done = []; $err = [];
$r->sudo(function ($r) use ($who, $n, $at, &$done, &$err) {
    $cts = $r->getContentTypeService(); $cs = $r->getContentService(); $type = $field = null;
    foreach ([['folder', 'name'], ['ng_article', 'title'], ['article', 'title']] as [$t, $f]) { try { $x = $cts->loadContentTypeByIdentifier($t); if ($x->getFieldDefinition($f)) { $type = $x; $field = $f; break; } } catch (Throwable) {} }
    while (microtime(true) < (float) $at) { usleep(2000); }
    for ($i = 1; $i <= (int) $n; ++$i) {
        try {
            $s = $cs->newContentCreateStruct($type, 'eng-GB'); $s->remoteId = "editor-$who-$i"; $s->setField($field, "Harbor report about the lighthouse and the old bridge, number $i of $who");
            $d = $cs->createContent($s, [$r->getLocationService()->newLocationCreateStruct(2)]); $done[] = $cs->publishVersion($d->getVersionInfo())->id;
        } catch (Throwable $e) { $m = $e; while ($m->getPrevious()) { $m = $m->getPrevious(); } $err[] = substr(preg_replace('/[0-9]{3,}(?= of)|SAVEPOINT_\w+/', '*', $m->getMessage()), 0, 110); }
    }
});
echo json_encode(['who' => $who, 'type' => $type ?? null, 'done' => $done, 'errors' => array_count_values($err)]), "\n";
