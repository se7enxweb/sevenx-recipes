<?php

/**
 * Renders a field of every registered field type once, without a value, in the given siteaccesses, as
 * ibexa_render_field() does on a page that shows all fields (a user field gets the anonymous user). A field type without a template block ends such a page
 * with an error.
 *
 *   php tests/DualKernel/field_blocks.php fh_eng bold_eng bold_ger
 *
 * Nothing is written to the database. Prints PASS or FAIL for every field type and
 * siteaccess and exits 0 or 1.
 */

declare(strict_types=1);

use App\Kernel;
use Ibexa\Contracts\Core\Repository\Values\Content\Field;
use Ibexa\Contracts\Core\Repository\Repository;
use Ibexa\Core\FieldType\FieldTypeRegistry;
use Ibexa\Core\FieldType\User\Value as UserValue;
use Ibexa\Core\MVC\Symfony\SiteAccess;
use Ibexa\Core\MVC\Symfony\Templating\Twig\Extension\FieldRenderingExtension;
use Ibexa\Core\Repository\Values\Content\Content;
use Ibexa\Core\Repository\Values\Content\VersionInfo;
use Ibexa\Contracts\Core\Repository\Values\Content\ContentInfo;
use Ibexa\Core\Repository\Values\ContentType\ContentType;
use Ibexa\Core\Repository\Values\ContentType\FieldDefinition;
use Ibexa\Core\Repository\Values\ContentType\FieldDefinitionCollection;
use Symfony\Component\Dotenv\Dotenv;

$root = dirname(__DIR__, 2);
require $root . '/vendor/autoload.php';
(new Dotenv())->bootEnv($root . '/.env');

$siteAccesses = array_slice($argv, 1);
if ($siteAccesses === []) {
    fwrite(STDERR, "usage: {$argv[0]} <siteaccess>...\n");
    exit(2);
}

$failures = 0;
foreach ($siteAccesses as $siteAccess) {
    // The environment "test" opens the private services; without debug, as on a live site.
    $kernel = new Kernel('test', false);
    $kernel->boot();
    $container = $kernel->getContainer()->get('test.service_container');
    $current = $container->get(SiteAccess::class);
    $current->name = $siteAccess;
    $current->matchingType = 'test';

    $language = $container->get('ibexa.config.resolver')->getParameter('languages')[0];
    $extension = $container->get('twig')->getExtension(FieldRenderingExtension::class);
    $fieldTypes = $container->get(FieldTypeRegistry::class)->getFieldTypes();
    ksort($fieldTypes);
    if (!isset($fieldTypes['ibexa_string'])) {
        echo "FAIL $siteAccess: the registered field types were not found\n";
        exit(1);
    }

    $repository = $container->get(Repository::class);
    $anonymous = (int) $container->get('ibexa.config.resolver')->getParameter('anonymous_user_id');

    $id = 0;
    foreach ($fieldTypes as $identifier => $fieldType) {
        ++$id;
        $settings = array_map(static fn (array $setting): mixed => $setting['default'] ?? null, $fieldType->getSettingsSchema());
        $contentInfo = new ContentInfo(['id' => 1, 'name' => 'Field types', 'mainLanguageCode' => $language]);
        $content = new Content([
            'versionInfo' => new VersionInfo(['contentInfo' => $contentInfo, 'versionNo' => 1, 'languageCodes' => [$language], 'initialLanguageCode' => $language, 'names' => [$language => 'Field types']]),
            'contentType' => new ContentType(['id' => $id, 'identifier' => 'field_types', 'fieldDefinitions' => new FieldDefinitionCollection([
                new FieldDefinition(['id' => $id, 'identifier' => 'field', 'fieldTypeIdentifier' => $identifier, 'fieldSettings' => $settings]),
            ])]),
            'internalFields' => [
                new Field(['id' => $id, 'fieldDefIdentifier' => 'field', 'fieldTypeIdentifier' => $identifier, 'languageCode' => $language, 'value' => $identifier === 'ibexa_user' ? new UserValue(['contentId' => $anonymous]) : $fieldType->getEmptyValue()]),
            ],
        ]);

        try {
            $repository->sudo(static fn (): string => $extension->renderField($content, 'field'));
            echo "PASS $siteAccess: $identifier\n";
        } catch (Throwable $e) {
            // A content query is shown by a request of its own. Its block was found when it asks for that request.
            if ($identifier === 'ibexa_content_query' && str_contains($e->getMessage(), 'Rendering a fragment can only be done when handling a Request')) {
                echo "PASS $siteAccess: $identifier: has a block; its query needs a request\n";
                continue;
            }
            ++$failures;
            echo "FAIL $siteAccess: $identifier: ", $e::class, ': ', strtok($e->getMessage(), "\n"), "\n";
        }
    }
    echo "$siteAccess: $id field types\n";
    $kernel->shutdown();
}
exit($failures === 0 ? 0 : 1);
