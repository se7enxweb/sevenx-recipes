<?php

/** Searches the demo through the repository: search.php <project> <word>... */
declare(strict_types=1);

use App\Kernel;
use Ibexa\Contracts\Core\Repository\Repository;
use Ibexa\Contracts\Core\Repository\Values\Content\Query;
use Ibexa\Contracts\Core\Repository\Values\Content\Query\Criterion\FullText;
use Symfony\Component\Dotenv\Dotenv;

[, $project] = $argv;
require $project . '/vendor/autoload.php';
(new Dotenv())->bootEnv($project . '/.env');
$kernel = new Kernel((string)$_SERVER['APP_ENV'], false);
$kernel->boot();
/** @var Repository $repository */
$repository = $kernel->getContainer()->get('ezpublish.api.repository');
$empty = 0;
foreach (array_slice($argv, 2) as $word) {
    $result = $repository->sudo(static fn (Repository $repository) => $repository->getSearchService()->findContent(
        new Query(['query' => new FullText($word), 'limit' => 3])
    ));
    $names = array_map(static fn ($hit): string => (string)$hit->valueObject->getName(), $result->searchHits);
    printf("search for \"%s\" in %s: %d found, first: %s\n", $word, $_SERVER['APP_ENV'], $result->totalCount, implode(' | ', $names));
    $empty += $result->totalCount === 0 ? 1 : 0;
}
exit($empty === 0 ? 0 : 1);
