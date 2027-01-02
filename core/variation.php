<?php // the first images of the demo in every size of the project
ini_set('memory_limit', '-1'); require 'vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env');
$kernel = new App\Kernel('dev', true); $kernel->boot(); $c = $kernel->getContainer(); $config = $c->get('trial.config')->getParameter('image_variations'); $r = $c->get('trial.repository'); $ok = $ko = 0; $err = [];
$ids = $c->get('trial.connection')->executeQuery("SELECT DISTINCT a.contentobject_id FROM ezcontentobject_attribute a JOIN ezcontentobject o ON o.id = a.contentobject_id AND o.current_version = a.version WHERE a.data_type_string = 'ezimage' AND a.data_text LIKE '%is_valid=\"1\"%' AND o.status = 1 ORDER BY 1")->fetchFirstColumn();
echo '   driver ', get_class($c->get('trial.imagine')), ', ', count($config), ' sizes, ', count($ids), " items with a picture\n";
foreach (array_slice($ids, 0, 5) as $id) { $r->sudo(function ($r) use ($id, $c, $config, &$ok, &$ko, &$err) { $o = $r->getContentService()->loadContent((int)$id);
  foreach ($o->getFields() as $f) { if (!$f->value instanceof Ibexa\Core\FieldType\Image\Value || $f->value->uri === null) { continue; }
    foreach (array_keys($config) as $n) { try { $v = $c->get('trial.variations')->getVariation($f, $o->versionInfo, $n); $p = 'public' . parse_url($v->uri, PHP_URL_PATH); @getimagesize($p) ? ++$ok : (++$ko && $err["no file: $n"] = 1); } catch (Throwable $e) { ++$ko; $err[get_class($e) . ': ' . substr($e->getMessage(), 0, 160)] = 1; } } } }); }
echo "   made $ok, failed $ko\n"; foreach (array_slice(array_keys($err), 0, 5) as $e) { echo "     $e\n"; } exit($ok > 0 && $ko === 0 ? 0 : 1);
