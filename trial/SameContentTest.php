<?php

/**
 * @copyright Copyright (C) Ibexa AS. All rights reserved.
 * @license For full copyright and license information view LICENSE file distributed with this source code.
 */
declare(strict_types=1);

namespace Ibexa\Tests\Integration\Core\Repository\Parallel;

use Doctrine\DBAL\Connection;
use Ibexa\Contracts\Core\Persistence\Content\VersionInfo;
use Ibexa\Core\Base\Exceptions\BadStateException;
use Ibexa\Core\Persistence\Legacy\Content\Gateway;
use Ibexa\DoctrineSchema\Database\MongoDb\MongoDbDriver;
use Ibexa\Tests\Core\Repository\Parallel\ParallelProcessList;

final class SameContentTest extends BaseParallelTestCase
{
    public function testPublishMultipleVersions(): void
    {
        if (MongoDbDriver::getUrl($this->getRawDatabaseConnection()) !== null) {
            self::markTestSkipped('Nobody waits for a lock on MongoDB, see ParallelChangesTest');
        }
        $repository = $this->getRepository();

        $contentService = $repository->getContentService();
        $content = $this->createFolder(
            [
                'eng-GB' => 'Content',
            ],
            $this->generateId('location', 2)
        );

        $version1 = $contentService->createContentDraft($content->contentInfo, $content->versionInfo);
        $version2 = $contentService->createContentDraft($content->contentInfo, $content->versionInfo);

        // Both processes start only after this one has locked the published version
        $gates = [$this->createGate(), $this->createGate()];

        $processList = new ParallelProcessList();
        foreach ([$version1, $version2] as $index => $version) {
            $gate = $gates[$index][1];
            $this->addParallelProcess($processList, static function () use ($version, $contentService, $gate): void {
                fread($gate, 1);
                try {
                    $contentService->publishVersion($version->versionInfo);
                } catch (\Throwable $e) {
                    for ($first = $e; $first->getPrevious() !== null; $first = $first->getPrevious());
                    fwrite(STDERR, "\nsecond editor gets " . $e::class . ': ' . $e->getMessage() . ' <- ' . $first->getMessage() . "\n");
                }
            });
        }

        $contentId = $content->id;
        $overlapped = false;
        $this->runParallelProcesses(
            $processList,
            function (Connection $connection) use ($contentId, $gates, &$overlapped): void {
                // To archive the published version is the first change of a publication. While its row is locked, both
                // processes have to stop there: each has seen the content as it was before the other one published.
                $connection->beginTransaction();
                try {
                    $connection->executeStatement(
                        'UPDATE ' . Gateway::CONTENT_VERSION_TABLE
                        . ' SET status = status WHERE contentobject_id = :contentId AND version = 1',
                        ['contentId' => $contentId]
                    );
                } finally {
                    foreach ($gates as $gate) {
                        fwrite($gate[0], '1');
                    }
                }
                try {
                    $overlapped = $this->waitForBlockedUpdates($connection, Gateway::CONTENT_VERSION_TABLE, 2);
                } finally {
                    $connection->rollBack();
                }
            }
        );
        self::assertTrue($overlapped, 'Both processes should publish at the same time');

        $show = function (string $when) use ($contentId): void {
            $c = $this->getRawDatabaseConnection();
            foreach ([
                'content' => 'SELECT current_version, status, name FROM ibexa_content WHERE id = ?',
                'versions' => 'SELECT version, status FROM ibexa_content_version WHERE contentobject_id = ? ORDER BY version',
                'fields' => 'SELECT version, COUNT(*) AS number FROM ibexa_content_field WHERE contentobject_id = ? GROUP BY version ORDER BY version',
                'names' => 'SELECT content_version, name FROM ibexa_content_name WHERE contentobject_id = ? ORDER BY content_version',
                'locations' => 'SELECT contentobject_version, path_identification_string, main_node_id = node_id AS is_main FROM ibexa_content_tree WHERE contentobject_id = ?',
                'assignments' => 'SELECT contentobject_version, parent_node FROM ibexa_node_assignment WHERE contentobject_id = ? ORDER BY contentobject_version',
                'aliases' => "SELECT COUNT(*) AS number FROM ibexa_url_alias_ml WHERE action IN (SELECT CONCAT('eznode:', node_id) FROM ibexa_content_tree WHERE contentobject_id = ?) AND is_original = 1",
                'index' => 'SELECT COUNT(*) AS links, COUNT(DISTINCT word_id) AS words FROM ibexa_search_object_word_link WHERE contentobject_id = ?',
            ] as $what => $sql) {
                fwrite(STDERR, "\n$when $what: " . json_encode($c->fetchAllAssociative($sql, [$contentId])));
            }
            fwrite(STDERR, "\n");
        };
        $show('after both');
        $version1 = $contentService->loadVersionInfo($version1->contentInfo, 2);
        $version2 = $contentService->loadVersionInfo($version2->contentInfo, 3);

        self::assertTrue(
            $version1->isPublished() && $version2->isDraft() || $version1->isDraft() && $version2->isPublished(),
            'One of the versions should be published and the other should be draft'
        );

        $connection = $this->getRawDatabaseConnection();
        $publishedVersions = $connection->fetchFirstColumn(
            'SELECT version FROM ' . Gateway::CONTENT_VERSION_TABLE
            . ' WHERE contentobject_id = :contentId AND status = :status',
            ['contentId' => $contentId, 'status' => VersionInfo::STATUS_PUBLISHED]
        );
        self::assertCount(1, $publishedVersions, 'Exactly one version should be published');
        self::assertSame(
            (int)$publishedVersions[0],
            (int)$connection->fetchOne(
                'SELECT current_version FROM ' . Gateway::CONTENT_ITEM_TABLE . ' WHERE id = :contentId',
                ['contentId' => $contentId]
            ),
            'The published version should be the current one'
        );
        foreach ([1, 2, 3] as $versionNo) {
            self::assertSame(
                'Content',
                (string)$contentService->loadContent($contentId, null, $versionNo)->getFieldValue('name'),
                "Version {$versionNo} should keep its content"
            );
        }
        // The editor who was refused publishes again
        $draft = $version1->isDraft() ? $version1 : $version2;
        $contentService->publishVersion($draft);
        $show('after the second try');
        self::assertSame($draft->versionNo, $contentService->loadContent($contentId)->getVersionInfo()->versionNo);
        self::assertSame(1, (int)$connection->fetchOne(
            'SELECT COUNT(*) FROM ibexa_content_version WHERE contentobject_id = ? AND status = 1',
            [$contentId]
        ));
    }
}
