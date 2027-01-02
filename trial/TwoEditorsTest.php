<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\Core\Repository\Parallel;

use Ibexa\Tests\Core\Repository\Parallel\ParallelProcessList;
use Throwable;

/** Only for the trial: two editors publish different content below the same location at the same time. */
final class TwoEditorsTest extends BaseParallelTestCase
{
    private const int ITEMS = 40;

    public function testTwoEditorsPublishDifferentContent(): void
    {
        $repository = $this->getRepository();
        $contentService = $repository->getContentService();
        $parent = $this->createFolder(['eng-GB' => 'Parent'], $this->generateId('location', 2));
        $drafts = [];
        foreach (['one', 'two'] as $editor) {
            for ($i = 0; $i < self::ITEMS; ++$i) {
                $type = $repository->getContentTypeService()->loadContentTypeByIdentifier('folder');
                $struct = $contentService->newContentCreateStruct($type, 'eng-GB');
                $struct->setField('name', "Page of editor $editor $i");
                $location = $repository->getLocationService()->newLocationCreateStruct($parent->contentInfo->mainLocationId);
                $drafts[$editor][] = $contentService->createContent($struct, [$location]);
            }
        }

        $report = tempnam(sys_get_temp_dir(), 'editors');
        $list = new ParallelProcessList();
        foreach ($drafts as $editor => $items) {
            $this->addParallelProcess($list, static function () use ($editor, $items, $contentService, $report): void {
                foreach ($items as $item) {
                    try {
                        $contentService->publishVersion($item->versionInfo);
                    } catch (Throwable $e) {
                        for ($first = $e; $first->getPrevious() !== null; $first = $first->getPrevious());
                        file_put_contents($report, "editor $editor: " . $e::class . ': ' . substr($first->getMessage(), 0, 160) . "\n", FILE_APPEND);
                    }
                }
            });
        }
        $this->runParallelProcesses($list);

        $errors = array_filter(explode("\n", (string)file_get_contents($report)));
        $published = 0;
        foreach (array_merge(...array_values($drafts)) as $item) {
            $published += $contentService->loadContentInfo($item->id)->published ? 1 : 0;
        }
        fwrite(STDERR, sprintf("\ntwo editors: %d of %d published, %d errors\n%s\n", $published, 2 * self::ITEMS, count($errors), implode("\n", array_keys(array_count_values($errors)))));
        self::assertSame([], $errors);
        self::assertSame(2 * self::ITEMS, $published);
    }
}
