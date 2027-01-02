<?php // item.php <editor> <number> <time>: one request of one editor: publishes one content item at that time, with a connection of its own
use App\Kernel; use Symfony\Component\Dotenv\Dotenv;
require getcwd() . '/vendor/autoload.php'; (new Dotenv())->bootEnv(getcwd() . '/.env');
[, $who, $i, $at] = $argv; $k = new Kernel((string) $_SERVER['APP_ENV'], false); $k->boot(); $c = $k->getContainer(); $r = null;
foreach (['ibexa.api.repository', 'ezpublish.api.repository', 'Ibexa\\Contracts\\Core\\Repository\\Repository'] as $id) { if ($r === null && $c->has($id)) { $r = $c->get($id); } }
if ($r === null) { fwrite(STDERR, 'no repository service'); exit(1); }
$out = ['remote' => "daily-$who-$i", 'late' => false, 'step' => 'type', 'id' => null, 'error' => null];
$r->sudo(function ($r) use ($who, $i, $at, &$out) {
    $cts = $r->getContentTypeService(); $cs = $r->getContentService(); $type = $field = null;
    foreach ([['folder', 'name'], ['ng_article', 'title'], ['article', 'title']] as [$t, $f]) { try { $x = $cts->loadContentTypeByIdentifier($t); if ($x->getFieldDefinition($f)) { $type = $x; $field = $f; break; } } catch (Throwable $e) {} }
    try {
        $s = $cs->newContentCreateStruct($type, 'eng-GB'); $s->remoteId = $out['remote']; $s->setField($field, "Harbor report about the lighthouse and the old bridge, number $i of $who");
        $out['step'] = 'draft'; $d = $cs->createContent($s, [$r->getLocationService()->newLocationCreateStruct(2)]);
        $out['late'] = microtime(true) > (float) $at; while (microtime(true) < (float) $at) { usleep(1000); }
        $out['step'] = 'publish'; $out['id'] = $cs->publishVersion($d->getVersionInfo())->id; $out['step'] = 'done';
    } catch (Throwable $e) {
        $m = $e; while ($m->getPrevious()) { $m = $m->getPrevious(); }
        $out['error'] = get_class($e) . ' / ' . substr(preg_replace('/SAVEPOINT \w+/', 'SAVEPOINT *', $m->getMessage()), 0, 120);
    }
});
echo json_encode($out), "\n";
