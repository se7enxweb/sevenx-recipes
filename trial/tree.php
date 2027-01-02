<?php

/** Addresses to ask in every siteaccess: tree.php <project>. Lines: siteaccess, own|tree|fixed, path */

declare(strict_types=1);

use Ibexa\Contracts\Core\Repository\Exceptions\NotFoundException;
use Ibexa\Contracts\Core\Repository\Repository;
use Ibexa\Contracts\Core\Repository\Values\Content\LocationQuery;
use Ibexa\Contracts\Core\Repository\Values\Content\Query\Criterion;
use Ibexa\Contracts\Core\Repository\Values\Content\Query\SortClause;

$root = $argv[1];
chdir($root);
require $root . '/vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv($root . '/.env');
$kernel = new App\Kernel((string) $_SERVER['APP_ENV'], false);
$kernel->boot();
$container = $kernel->getContainer();
$repository = $container->get('ezpublish.api.repository');
$parameter = static function (string $name, string $siteAccess, array $groups) use ($container): mixed {
    foreach ([$siteAccess, ...$groups, 'default'] as $scope) {
        if ($container->hasParameter("ibexa.site_access.config.$scope.$name")) {
            return $container->getParameter("ibexa.site_access.config.$scope.$name");
        }
    }

    return null;
};
$groupsOf = ['fh_eng' => ['fh_group', 'frontend_group'], 'bold_eng' => ['bold_group', 'frontend_group'], 'bold_ger' => ['bold_group', 'frontend_group'],
    'adminui' => ['admin_group'], 'legacy_site' => ['legacy_group'], 'legacy_admin' => ['legacy_group']];
$repository->sudo(static function (Repository $repository) use ($groupsOf, $parameter): void {
    $query = new LocationQuery(['filter' => new Criterion\Subtree('/1/'), 'sortClauses' => [new SortClause\Location\Id()], 'limit' => 1000]);
    $sections = [];
    foreach ($repository->getSearchService()->findLocations($query)->searchHits as $hit) {
        $parts = explode('/', trim($hit->valueObject->pathString, '/'));
        // by site: the third level below the root 2, the second one elsewhere
        $sections[implode('/', array_slice($parts, 0, ($parts[1] ?? '') === '2' ? 3 : 2))][] = $hit->valueObject;
    }
    $locations = [];
    foreach ($sections as $name => $all) {
        $step = max(1, (int) ceil(count($all) / 18));
        $taken = array_values(array_filter($all, static fn (int $i): bool => $i % $step === 0, ARRAY_FILTER_USE_KEY));
        fwrite(STDERR, "below $name: " . count($taken) . ' of ' . count($all) . "\n");
        array_push($locations, ...$taken);
    }
    $aliases = $repository->getURLAliasService();
    foreach ($groupsOf as $siteAccess => $groups) {
        $languages = $parameter('languages', $siteAccess, $groups) ?: ['eng-GB'];
        $rootId = (int) $parameter('content.tree_root.location_id', $siteAccess, $groups);
        $address = static function ($location) use ($aliases, $languages): ?string {
            try {
                return $aliases->reverseLookup($location, null, null, $languages)->path;
            } catch (NotFoundException) {
                return null;
            }
        };
        $rootPath = $rootId > 2 ? $address($repository->getLocationService()->loadLocation($rootId)) : '';
        fwrite(STDERR, "$siteAccess: root $rootId, address of the root '$rootPath', languages " . implode(',', $languages) . "\n");
        foreach ($locations as $location) {
            $path = $address($location);
            if ($path === null || $path === '/') {
                continue;
            }
            if ($rootPath !== '' && $rootPath !== null && str_starts_with($path, $rootPath . '/')) {
                echo "$siteAccess\town\t", substr($path, strlen($rootPath)), "\n";
            }
            echo "$siteAccess\ttree\t$path\n";
        }
        foreach (['/', '/content/view/full/2', '/content/view/full/177', '/content/view/full/43', '/content/view/sitemap/2', '/content/download/1/1', '/content/search?SearchText=fitness',
            '/user/login', '/user/register', '/ezinfo/about', '/trialmodule/hello', '/trialword/forward', '/trialword/moved', '/trialoffer', '/trialoffermoved', '/trialwild/hello', '/trialwildmoved/hello',
            '/there-is-no-such-page', '/login'] as $path) {
            echo "$siteAccess\tfixed\t$path\n";
        }
    }
});
