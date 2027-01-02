<?php // the first images of the content in the variations of the project, through the service the templates use
ini_set('memory_limit', '-1'); require 'vendor/autoload.php'; if (!class_exists('AppKernel')) { require 'app/AppKernel.php'; }
$kernel = new AppKernel('dev', true); $kernel->boot(); $c = $kernel->getContainer();
$service = null; foreach (['ezpublish.fieldType.ezimage.variation_service', 'ezpublish.image_alias.imagine.alias_generator'] as $id) { if ($c->has($id)) { $service = $c->get($id); echo "   service $id\n"; break; } }
if ($service === null) { echo "   no public service for image variations\n"; exit(2); }
$config = $c->get('ezpublish.config.resolver')->getParameter('image_variations'); echo '   variations: ', count($config), ', liip driver: ', $c->hasParameter('liip_imagine.driver_service') ? $c->getParameter('liip_imagine.driver_service') : '?', "\n";
$db = $c->get('doctrine')->getConnection(); $repository = $c->get('ezpublish.api.repository');
$ids = $db->query("SELECT DISTINCT a.contentobject_id FROM ezcontentobject_attribute a JOIN ezcontentobject o ON o.id = a.contentobject_id AND o.current_version = a.version WHERE a.data_type_string = 'ezimage' AND a.data_text LIKE '%is_valid=\"1\"%' AND o.status = 1 ORDER BY 1")->fetchAll(PDO::FETCH_COLUMN);
echo '   content with an image: ', count($ids), "\n"; $ok = $ko = 0; $errors = [];
foreach (array_slice($ids, 0, 5) as $id) { $repository->sudo(function ($r) use ($id, $service, $config, &$ok, &$ko, &$errors) {
    $content = $r->getContentService()->loadContent($id);
    foreach ($content->getFields() as $field) { if (!$field->value instanceof eZ\Publish\Core\FieldType\Image\Value || $field->value->uri === null) { continue; }
        foreach (array_keys($config) as $name) { try { $v = $service->getVariation($field, $content->versionInfo, $name); $f = 'web' . parse_url($v->uri, PHP_URL_PATH); $s = @getimagesize($f); if ($s) { ++$ok; if ($ok <= 4) { echo "   content $id, $name: {$s[0]} x {$s[1]}\n"; } } else { ++$ko; $errors["no file for $name: $f"] = 1; } } catch (Throwable $e) { ++$ko; $errors[get_class($e) . ': ' . substr($e->getMessage(), 0, 160)] = 1; } } } }); }
echo "   variations made: $ok, failed: $ko\n"; foreach (array_slice(array_keys($errors), 0, 6) as $e) { echo "     $e\n"; } exit($ok > 0 && $ko === 0 ? 0 : 1);
