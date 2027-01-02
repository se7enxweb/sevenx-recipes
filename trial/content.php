<?php

/** Creates, publishes, finds and removes an article-like item through the repository: content.php <project> create|lookup|trace|remove [site|root, or the address for trace] */
declare(strict_types=1);

use App\Kernel;
use Ibexa\Contracts\Core\Repository\Exceptions\NotFoundException;
use Ibexa\Contracts\Core\Repository\Repository;
use Ibexa\Contracts\Core\Repository\Values\Content\Query;
use Ibexa\Contracts\Core\Repository\Values\Content\Query\Criterion;
use Symfony\Bundle\FrameworkBundle\Console\Application;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\ArrayInput;
use Symfony\Component\Dotenv\Dotenv;

[, $project, $step] = $argv;
$place = $argv[3] ?? 'site';
require $project . '/vendor/autoload.php';
(new Dotenv())->bootEnv($project . '/.env');
$kernel = new Kernel((string)$_SERVER['APP_ENV'], false);
$kernel->boot();
if ($step === 'trace') {
    // one request without the server, so that an error is not turned into the error page
    $request = Symfony\Component\HttpFoundation\Request::create('http://127.0.0.1:8081' . $place);
    try {
        echo 'trace: HTTP ', $kernel->handle($request, 1, false)->getStatusCode(), "\n";
    } catch (Throwable $e) {
        for ($error = $e; $error !== null; $error = $error->getPrevious()) {
            echo 'trace: ', $error::class, ': ', $error->getMessage(), ' in ', $error->getFile(), ':', $error->getLine(), "\n";
            $last = $error;
        }
        echo preg_replace('/^/m', 'trace: ', implode("\n", array_slice(explode("\n", $last->getTraceAsString()), 0, 60))), "\n";
    }
    foreach (['_route', '_controller', 'locationId', 'contentId', 'viewType', 'module_uri'] as $name) {
        $value = $request->attributes->get($name);
        echo "trace: $name = ", is_scalar($value) ? $value : get_debug_type($value), "\n";
    }
    echo 'trace: siteaccess = ', $request->attributes->get('siteaccess')?->name, "\n";
    foreach ($kernel->getContainer()->get('router')->all() as $router) {
        try {
            $match = $router instanceof Symfony\Component\Routing\Matcher\RequestMatcherInterface ? $router->matchRequest($request) : ['_controller' => 'not asked'];
            $answer = ($match['_route'] ?? '-') . ' ' . (is_string($match['_controller'] ?? null) ? $match['_controller'] : '-') . ' location ' . ($match['locationId'] ?? '-');
        } catch (Throwable $e) {
            $answer = $e::class;
        }
        echo 'trace: router ', $router::class, ': ', $answer, "\n";
    }
    exit(0);
}
if ($step === 'lookup') {
    // A script that starts the kernel itself, without the console: nobody has chosen a siteaccess
    $repository = $kernel->getContainer()->get('ezpublish.api.repository');
    try {
        $path = $repository->sudo(static function (Repository $repository): string {
            $info = $repository->getContentService()->loadContentInfoByRemoteId('production-trial');
            echo 'language ', $info->mainLanguageCode, ', always available: ', var_export($info->alwaysAvailable, true), "\n";

            return $repository->getURLAliasService()->reverseLookup($repository->getLocationService()->loadLocation($info->mainLocationId))->path;
        });
        echo 'without a siteaccess: ', $path, "\n";
    } catch (Throwable $e) {
        echo 'without a siteaccess: ', $e::class, ': ', $e->getMessage(), "\n";
    }
    try {
        $path = $repository->sudo(static function (Repository $repository): string {
            $info = $repository->getContentService()->loadContentInfoByRemoteId('production-trial');
            $location = $repository->getLocationService()->loadLocation($info->mainLocationId);

            return $repository->getURLAliasService()->reverseLookup($location, null, null, [$info->mainLanguageCode])->path;
        });
        echo 'without a siteaccess, with the languages: ', $path, "\n";
    } catch (Throwable $e) {
        echo 'without a siteaccess, with the languages: WRONG: ', $e::class, ': ', $e->getMessage(), "\n";
        exit(1);
    }
    exit(0);
}
// Everything else as a command of the console, which chooses the siteaccess as for every command of a site
$work = static function () use ($kernel, $step, $place): int {
    /** @var Repository $repository */
    $repository = $kernel->getContainer()->get('ezpublish.api.repository');
    $repository->getPermissionResolver()->setCurrentUserReference($repository->getUserService()->loadUserByLogin('admin'));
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
        // below the root of the site, where its own content is; or beside it, where no page of the site is
        $treeRoot = (int)$kernel->getContainer()->get('ibexa.config.resolver')->getParameter('content.tree_root.location_id');
        $parent = $place === 'site' ? $treeRoot : 2;
        echo "root of the site: $treeRoot, the content is created in $parent\n";
        $draft = $contents->createContent($struct, [$repository->getLocationService()->newLocationCreateStruct($parent)]);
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
        $path = $repository->getURLAliasService()->reverseLookup($location)->path;
        echo "address in the whole tree: $path\n";
        // the site leaves out the address of its own root
        $rootPath = $repository->getURLAliasService()->reverseLookup($repository->getLocationService()->loadLocation($treeRoot))->path;
        echo 'address ', $place === 'site' && str_starts_with($path, $rootPath . '/') ? substr($path, strlen($rootPath)) : $path, "\n";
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

    return 0;
};
$command = new Command('trial:content');
$command->setCode($work);
$application = new Application($kernel);
$application->setAutoExit(false);
if (method_exists($application, 'addCommand')) {
    $application->addCommand($command);
} else {
    $application->add($command);
}
exit($application->run(new ArrayInput(['command' => 'trial:content'])));
