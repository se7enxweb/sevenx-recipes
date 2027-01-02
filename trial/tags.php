<?php

/** The block of the tags bundle is used for "eztags": tags.php <project>. Prints the length of what a field with one tag shows. */

declare(strict_types=1);

$root = $argv[1];
chdir($root);
require $root . '/vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv($root . '/.env');
$kernel = new App\Kernel('test', false);
$kernel->boot();
$container = $kernel->getContainer()->get('test.service_container');
$siteAccess = $container->get(Ibexa\Core\MVC\Symfony\SiteAccess::class);
$siteAccess->name = 'fh_eng';
$siteAccess->matchingType = 'test';
$shown = $container->get(Ibexa\Contracts\Core\Repository\Repository::class)->sudo(static function () use ($container): string {
    $tags = iterator_to_array($container->get(Netgen\TagsBundle\API\Repository\TagsService::class)->loadTagChildren(null, 0, 1));
    if ($tags === []) {
        exit("WRONG: the demo has no tag\n");
    }
    $field = new Ibexa\Contracts\Core\Repository\Values\Content\Field(['value' => new Netgen\TagsBundle\Core\FieldType\Tags\Value($tags), 'fieldTypeIdentifier' => 'eztags']);
    $html = $container->get('ibexa.templating.field_block_renderer')->renderContentFieldView($field, 'eztags', ['parameters' => [], 'attr' => []]);

    return str_contains($html, htmlspecialchars((string) $tags[0]->getKeyword())) ? 'with its keyword' : 'WITHOUT its keyword';
});
echo "a field with one tag is shown $shown\n";
exit($shown === 'with its keyword' ? 0 : 1);
