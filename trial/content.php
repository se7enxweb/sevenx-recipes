<?php

/** Creates, publishes, finds and removes an article-like item through the repository: content.php <project> create|remove */
declare(strict_types=1);

use App\Kernel;
use Ibexa\Contracts\Core\Repository\Exceptions\NotFoundException;
use Ibexa\Contracts\Core\Repository\Repository;
use Ibexa\Contracts\Core\Repository\Values\Content\Query;
use Ibexa\Contracts\Core\Repository\Values\Content\Query\Criterion;
use Symfony\Component\Dotenv\Dotenv;

[, $project, $step] = $argv;
require $project . '/vendor/autoload.php';
(new Dotenv())->bootEnv($project . '/.env');
$kernel = new Kernel((string)$_SERVER['APP_ENV'], false);
$kernel->boot();
/** @var Repository $repository */
$repository = $kernel->getContainer()->get('ezpublish.api.repository');
$repository->getPermissionResolver()->setCurrentUserReference($repository->getUserService()->loadUserByLogin('admin'));
// Exponential's handler would only say that something unexpected has happened
set_exception_handler(static function (Throwable $e): void {
    echo 'WRONG: ', $e::class, ': ', $e->getMessage(), ' in ', $e->getFile(), ':', $e->getLine(), "\n";
    exit(1);
});
$remote = 'production-trial';
$word = 'Quokkaberry';
$search = static function () use ($repository, $word): array {
    $counts = [];
    foreach (['text' => new Criterion\FullText($word), 'name' => new Criterion\ContentName($word . '*')] as $kind => $criterion) {
        $counts[$kind] = $repository->getSearchService()->findContent(new Query(['query' => $criterion]))->totalCount;
    }

    return $counts;
};
$check = static function (bool $right, string $what): void {
    echo $right ? 'right: ' : 'WRONG: ', $what, "\n";
    if (!$right) {
        exit(1);
    }
};
$contents = $repository->getContentService();
/** The step itself, so that no handler installed meanwhile hides a fault */
$run = static function (callable $step): void {
    try {
        $step();
    } catch (Throwable $e) {
        echo 'WRONG: ', $e::class, ': ', $e->getMessage(), ' in ', $e->getFile(), ':', $e->getLine(), "\n";
        exit(1);
    }
};
if ($step === 'create') {
    $check($search() === ['text' => 0, 'name' => 0], 'the word is not in the site before');
    // Each project has types of its own: one that needs nothing but lines of text
    $types = [];
    foreach ($repository->getContentTypeService()->loadContentTypeGroups() as $group) {
        foreach ($repository->getContentTypeService()->loadContentTypes($group) as $candidate) {
            $strings = $others = 0;
            foreach ($candidate->getFieldDefinitions() as $field) {
                $isString = in_array($field->fieldTypeIdentifier, ['ibexa_string', 'ezstring'], true);
                $strings += $isString ? 1 : 0;
                $others += !$isString && $field->isRequired ? 1 : 0;
            }
            if ($strings > 0 && $others === 0) {
                $types[$candidate->identifier] = $candidate;
            }
        }
    }
    echo 'types that need only text: ', implode(' ', array_keys($types)), "\n";
    $type = null;
    foreach (['folder', 'ng_category', 'ng_article', 'article', 'ng_landing_page'] as $identifier) {
        $type ??= $types[$identifier] ?? null;
    }
    $type ??= reset($types);
    echo 'type: ', $type->identifier, "\n";
    $struct = $contents->newContentCreateStruct($type, $type->mainLanguageCode);
    $struct->remoteId = $remote;
    foreach ($type->getFieldDefinitions() as $field) {
        if ($field->fieldTypeIdentifier === 'ibexa_string' || $field->fieldTypeIdentifier === 'ezstring') {
            $struct->setField($field->identifier, $word . ' first');
        }
    }
    $draft = $contents->createContent($struct, [$repository->getLocationService()->newLocationCreateStruct(2)]);
    $contents->publishVersion($draft->versionInfo);
    $check($search() === ['text' => 1, 'name' => 1], 'published, and the search finds it by text and by name');
    $content = $contents->loadContentByRemoteId($remote);
    $next = $contents->createContentDraft($content->contentInfo);
    $update = $contents->newContentUpdateStruct();
    foreach ($content->getFields() as $field) {
        if (is_object($field->value) && (string)$field->value === $word . ' first') {
            $update->setField($field->fieldDefIdentifier, $word . ' second');
        }
    }
    $contents->publishVersion($contents->updateContent($next->versionInfo, $update)->versionInfo);
    $content = $contents->loadContentByRemoteId($remote);
    $check($content->versionInfo->versionNo === 2 && $content->getName() === $word . ' second', 'version 2 is published: ' . $content->getName());
    $location = $repository->getLocationService()->loadLocation($content->contentInfo->mainLocationId);
    // This script has no siteaccess, so no list of languages: the address is asked for in the language of the content
    $run(static function () use ($repository, $location, $content): void {
        $language = $content->contentInfo->mainLanguageCode;
        $given = $repository->getURLAliasService()->listLocationAliases($location, false, null, true);
        echo 'language ', $language, ', always available: ', var_export($content->contentInfo->alwaysAvailable, true), ', addresses: ';
        foreach ($given as $alias) {
            echo $alias->path, ' (', implode(' ', $alias->languageCodes), ') ';
        }
        $path = $repository->getURLAliasService()->reverseLookup($location, null, null, [$language])->path;
        echo "\naddress ", $path, "\n";
    });
} else {
    $contents->deleteContent($contents->loadContentInfoByRemoteId($remote));
    try {
        $contents->loadContentInfoByRemoteId($remote);
        $gone = false;
    } catch (NotFoundException) {
        $gone = true;
    }
    $check($gone, 'removed');
    $check($search() === ['text' => 0, 'name' => 0], 'the search does not find it any more');
}
