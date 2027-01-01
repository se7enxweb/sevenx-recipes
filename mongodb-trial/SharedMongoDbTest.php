<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial;

use Closure;
use Ibexa\Contracts\Core\Test\IbexaKernelTestCase;
use Ibexa\DoctrineSchema\MongoDb\Connection;
use Ibexa\DoctrineSchema\MongoDb\ConnectionSettings;
use Ibexa\Tests\Integration\Core\IO\FlysystemTestAdapterInterface;
use MongoDB\Driver\Manager;
use PHPUnit\Framework\Attributes\DataProvider;
use RuntimeException;
use Symfony\Component\Process\Process;
use Throwable;

/**
 * Exponential and the platform work in turns on one MongoDB. Each fault is written down and the work goes on, so that
 * one run names all of them.
 */
final class SharedMongoDbTest extends IbexaKernelTestCase
{
    private const string URL = 'mongodb://127.0.0.1:27017';

    private string $database;

    private Comparison $comparison;

    /** @var array{faults: string[], notes: string[], log: string[], compared: int, checks: int} */
    private array $report = ['faults' => [], 'notes' => [], 'log' => [], 'compared' => 0, 'checks' => 0];

    protected static function getKernelClass(): string
    {
        return TrialKernel::class;
    }

    /**
     * @return iterable<string, array{string}>
     */
    public static function provideInstallers(): iterable
    {
        yield 'database made by Exponential' => ['exponential'];
        yield 'database made by the platform' => ['platform'];
    }

    public function testTheComparisonFindsWhatItLooksFor(): void
    {
        $one = ['$numberInt' => '1'];
        self::assertSame(
            ['a' => ['$integer' => '1'], 'b' => [['$integer' => '1'], '1', ['$numberDouble' => '1.0']]],
            Comparison::joinIntegers(['a' => $one, 'b' => [['$numberLong' => '1'], '1', ['$numberDouble' => '1.0']]])
        );
        $before = [
            'ezcontentobject' => ['id=1' => ['id' => $one, 'name' => 'a', 'x' => null], 'id=2' => ['id' => ['$numberInt' => '2'], 'name' => 'b']],
            'ezsequence' => ['_id=a' => ['_id' => 'a', 'seq' => ['$numberInt' => '9']]],
        ];
        $same = (new Comparison())->compare('a', $before, $before, []);
        self::assertSame([3, 3, []], [$same['compared'], $same['same'], $same['faults']]);

        $after = $before;
        unset($after['ezcontentobject']['id=1']['x']);
        $after['ezcontentobject']['id=1']['name'] = $one;
        $after['ezcontentobject']['id=2']['name'] = 'c';
        $after['ezsequence']['_id=a']['seq'] = ['$numberInt' => '8'];
        self::assertSame([
            'ezcontentobject id=1: name was string and is numberInt: ["a",{"$numberInt":"1"}]',
            'ezcontentobject id=1: the field x is lost, was null',
            'ezcontentobject id=2: changed, and belongs to content 2: name "b" -> "c"',
            'ezsequence _id=a: went from 9 to 8',
        ], (new Comparison())->compare('a', $before, $after, [1])['faults']);

        $comparison = new Comparison();
        $comparison->compare('a', [], ['ezcontentobject' => ['id=1' => ['id' => $one]]], [1]);
        $comparison->compare('b', [], ['ezcontentobject' => ['id=2' => ['id' => '2']]], [1]);
        self::assertCount(1, $comparison->compareWriters('a', 'b')['conflicts']);
    }

    #[DataProvider('provideInstallers')]
    public function testBothWorkInTurns(string $installer): void
    {
        $directory = (string)getenv('EXPONENTIAL_DIR');
        self::assertDirectoryExists($directory . '/kernel');
        $this->database = 'trial_' . $installer;
        $url = self::URL . '/' . $this->database;
        putenv("DATABASE_URL=$url");
        $_ENV['DATABASE_URL'] = $_SERVER['DATABASE_URL'] = $url;
        $connection = new Connection(ConnectionSettings::fromUrl($url));
        $connection->runOutsideTransaction(['dropDatabase' => 1]);
        $mount = sys_get_temp_dir() . '/trial-mount-' . $installer;
        if (!is_dir($mount)) {
            mkdir($mount);
        }

        $this->comparison = new Comparison();
        $exponential = new ExponentialCalls($directory, $this->database, $mount);
        $platform = new PlatformCalls($this->restart(...), $connection, $directory, $mount);
        try {
            if ($installer === 'exponential') {
                $this->step('Exponential installs', $exponential, [], '/./', static fn () => $exponential->install());
                $this->scenario($exponential, $platform, 'eng-US', fn () => $this->step(
                    'The platform installs on a database with content',
                    $platform,
                    [],
                    '/^$/',
                    fn () => $this->install($url)
                ));
            } else {
                $this->step('The platform installs', $platform, [], '/./', fn () => $this->install($url));
                $this->scenario($platform, $exponential, 'eng-GB', null);
            }
            $writers = $this->comparison->compareWriters(ExponentialCalls::NAME, PlatformCalls::NAME);
            $this->report['log'][] = "Fields that both have written: {$writers['fields']}";
            $this->report['notes'] = [...$this->report['notes'], ...$writers['notes']];
            foreach ($writers['conflicts'] as $conflict) {
                $this->fault('Two types: ' . $conflict);
            }
            if ($writers['fields'] === 0) {
                $this->fault('No field was written by both');
            }
        } catch (Throwable $e) {
            $this->fault('The work ended early: ' . $e);
        } finally {
            $this->writeReport($installer);
        }

        self::assertGreaterThan(0, $this->report['compared'], 'Documents were compared');
        self::assertSame([], $this->report['faults']);
    }

    /**
     * @param (Closure(): mixed)|null $afterFirst what comes between the work of the first and the second side
     */
    private function scenario(
        ExponentialCalls|PlatformCalls $first,
        ExponentialCalls|PlatformCalls $second,
        string $main,
        ?Closure $afterFirst
    ): void {
        $a = $first::NAME;
        $b = $second::NAME;
        $other = 'ger-DE';
        $pictures = [$this->makePicture('one', 40), $this->makePicture('two', 60)];
        $sums = array_map(sha1_file(...), $pictures);

        // The first side makes everything
        $this->step("$a adds a language", $first, [], Comparison::TYPES, static fn () => $first->addLanguage($other));
        $class = $this->step("$a makes a content type", $first, [], Comparison::TYPES, static fn () => $first->createClass('trial_item', $main));
        $make = fn ($side, string $title, int $parent, array $related = []): int => $this->step(
            $side::NAME . " creates \"$title\"",
            $side,
            null,
            '/^(ezkeyword|ezimagefile)$/',
            static fn () => $side->create('trial_item', $main, $parent, [
                'title' => $title,
                'tags' => ['apple', 'pear'],
                'related' => $related,
                'picture' => ['path' => $pictures[0], 'text' => 'Picture of ' . $title],
            ])
        );
        $kept = $make($first, 'Kept', 1);
        $place = $make($first, 'Place', 1);
        $item = $make($first, 'Item', 1, [$kept, $place]);
        $keyword = '/^(ezkeyword|ezimagefile)$/';
        $this->step("$a translates", $first, [$item], $keyword, static fn () => $first->edit($item, $other, [
            'title' => 'Ding', 'tags' => ['Apfel'], 'related' => [$place], 'picture' => ['path' => $pictures[1], 'text' => 'Bild'],
        ]));
        $expected = static fn (string $title, array $tags, array $related, string $text, string $sum, string $path): array => [
            'title' => $title, 'tags' => $tags, 'related' => $related,
            'picture' => ['text' => $text, 'file' => $sum], 'name' => $title, 'path' => $path,
        ];
        $state = ['version' => 2, 'section' => 1, 'owner' => 14, 'parent' => 1, 'languages' => [
            $main => $expected('Item', ['apple', 'pear'], [$kept, $place], 'Picture of Item', $sums[0], 'item'),
            $other => $expected('Ding', ['Apfel'], [$place], 'Bild', $sums[1], 'ding'),
        ]];
        $user = $this->step("$a makes a user", $first, null, '/^$/', static fn () => $first->createUser('trial_user', $main, 'Trial-Passw0rd-1'));
        $role = $this->step("$a makes a role", $first, [], Comparison::ROLES, static fn () => $first->createRole('Trial role', $class, $user, $place));
        $inside = $make($first, 'Inside', $place);
        $draft = $this->step("$a leaves a draft", $first, [$item], $keyword, static fn () => $first->draft($item, $main, [
            'title' => 'Item of a draft', 'tags' => ['plum'], 'related' => [$kept],
        ]));
        $this->step("$a locks", $first, [$kept], '/^$/', static fn () => $first->lock($kept, 'locked'));
        $this->step("$a stores a file", $first, [], Comparison::FILES, static fn () => $first->storeFile('original/text/first.txt', "of $a"));
        if ($afterFirst !== null) {
            $afterFirst();
        }

        // As long as only Exponential has linked keywords, all versions of a field share them: those of the draft count.
        // With the platform each version has its own.
        $state['languages'][$main]['tags'] = $a === ExponentialCalls::NAME ? ['plum'] : ['apple', 'pear'];

        // Both read the same
        $this->agree('the item', $state, $first, $second, 'read', $item);
        $this->agree('version 1 of the item', ['languages' => [
            $main => array_slice($state['languages'][$main], 0, 4),
        ]], $first, $second, 'read', $item, 1);
        $this->agree('the password', true, $first, $second, 'checkPassword', 'trial_user', 'Trial-Passw0rd-1');
        $this->agree('a wrong password', false, $first, $second, 'checkPassword', 'trial_user', 'Trial-Passw0rd-2');
        $policies = [['content', 'edit', ['Class' => [(string)$class], 'Section' => ['1']]]];
        $this->agree('the policies', $policies, $first, $second, 'policies', $role);
        $this->agree('the user edits below the place', true, $first, $second, 'canEdit', $user, $inside);
        $this->agree('the user edits elsewhere', false, $first, $second, 'canEdit', $user, $kept);
        $this->agree('locked content', true, $first, $second, 'isLocked', $kept);
        $this->agree('content that is not locked', false, $first, $second, 'isLocked', $item);
        $this->agree('the stored file', ['size' => strlen("of $a"), 'contents' => "of $a"], $first, $second, 'readFile', 'original/text/first.txt');

        // The second side goes on
        $this->step("$b publishes the draft of $a", $second, [$item], $keyword, static fn () => $second->publish($item, $draft));
        $state['version'] = $draft;
        $state['languages'][$main] = $expected('Item of a draft', ['plum'], [$kept], 'Picture of Item', $sums[0], 'item-of-a-draft');
        $this->agree('the published draft', $state, $first, $second, 'read', $item);
        $state['version'] = $this->step("$b edits", $second, [$item], $keyword, static fn () => $second->edit($item, $main, [
            'title' => 'Item again', 'tags' => ['cherry', 'pear'], 'related' => [$place, $kept],
            'picture' => ['path' => $pictures[1], 'text' => 'Another'],
        ]));
        $state['languages'][$main] = $expected('Item again', ['cherry', 'pear'], [$place, $kept], 'Another', $sums[1], 'item-again');
        $this->agree('the edited item', $state, $first, $second, 'read', $item);
        $old = ['languages' => [
            $main => ['tags' => ['plum']] + array_slice($expected('Item of a draft', ['plum'], [$kept], 'Picture of Item', $sums[0], ''), 0, 4),
            $other => array_slice($state['languages'][$other], 0, 4),
        ]];
        $this->agree('the keywords of an older version', $old, $first, $second, 'read', $item, $draft);
        $copy = $this->step("$b copies", $second, null, $keyword, static fn () => $second->copy($item, $place));
        if ($copy !== null) {
            $copied = $this->read($second, $copy);
            $this->check("$b reads its copy", ['Item again', 'Ding'], array_column($copied['languages'] ?? [], 'title'), true);
            $this->agree('the copy', $copied, $first, $second, 'read', $copy);
        }
        $this->step("$b moves", $second, [$item], '/^$/', static fn () => $second->move($item, $place));
        $state['parent'] = $place;
        // The copy is there already and has the names without a number
        $state['languages'][$main]['path'] = 'place/item-again2';
        $state['languages'][$other]['path'] = 'place/ding2';
        $this->agree('the moved item', $state, $first, $second, 'read', $item);
        $this->step("$b removes a translation", $second, [$item], $keyword, static fn () => $second->removeTranslation($item, $other));
        unset($state['languages'][$other]);
        $this->agree('the item without the translation', $state, $first, $second, 'read', $item);
        $this->step("$b changes the password", $second, [$user], '/^$/', static fn () => $second->setPassword($user, 'Trial-Passw0rd-3'));
        $this->agree('the new password', true, $first, $second, 'checkPassword', 'trial_user', 'Trial-Passw0rd-3');
        $this->agree('the old password', false, $first, $second, 'checkPassword', 'trial_user', 'Trial-Passw0rd-1');
        $this->step("$b adds a policy", $second, [], Comparison::ROLES, static fn () => $second->addPolicy($role, 'content', 'versionread', 2));
        $policies[] = ['content', 'versionread', ['Section' => ['2']]];
        $this->agree('the policies after the change', $policies, $first, $second, 'policies', $role);
        $this->agree('the user still edits below the place', true, $first, $second, 'canEdit', $user, $inside);
        $this->agree('the user still does not edit elsewhere', false, $first, $second, 'canEdit', $user, $kept);
        $this->step("$b unlocks", $second, [$kept], '/^$/', static fn () => $second->lock($kept, 'not_locked'));
        $this->agree('unlocked content', false, $first, $second, 'isLocked', $kept);
        $number = $this->step("$b changes only the title", $second, [$kept], $keyword, static fn () => $second->edit($kept, $main, ['title' => 'Kept on']));
        $this->agree('the content with a new title', ['version' => $number, 'section' => 1, 'owner' => 14, 'parent' => 1, 'languages' => [
            $main => $expected('Kept on', ['apple', 'pear'], [], 'Picture of Kept', $sums[0], 'kept-on'),
        ]], $first, $second, 'read', $kept);
        $this->step("$b locks", $second, [$inside], '/^$/', static fn () => $second->lock($inside, 'locked'));
        $this->agree("content $b has locked", true, $first, $second, 'isLocked', $inside);
        $this->step("$b deletes the file of $a", $second, [], Comparison::FILES, static fn () => $second->deleteFile('original/text/first.txt'));
        $this->agree('the deleted file', null, $first, $second, 'readFile', 'original/text/first.txt');
        $this->step("$b stores a file", $second, [], Comparison::FILES, static fn () => $second->storeFile('original/text/second.txt', "of $b!"));
        $this->agree("the file of $b", ['size' => strlen("of $b!"), 'contents' => "of $b!"], $first, $second, 'readFile', 'original/text/second.txt');
        $late = $make($second, 'Late', 1, [$item]);
        $open = $this->step("$b leaves a draft", $second, [$late], $keyword, static fn () => $second->draft($late, $main, ['title' => 'Later', 'tags' => ['fig']]));

        // And the first side again, on what the second has written
        $this->step("$a publishes the draft of $b", $first, [$late], $keyword, static fn () => $first->publish($late, $open));
        $lateState = ['version' => $open, 'section' => 1, 'owner' => 14, 'parent' => 1, 'languages' => [
            $main => $expected('Later', ['fig'], [$item], 'Picture of Late', $sums[0], 'later'),
        ]];
        $this->agree('the draft of the second side', $lateState, $first, $second, 'read', $late);
        $state['version'] = $this->step("$a edits again", $first, [$item], $keyword, static fn () => $first->edit($item, $main, ['title' => 'Item at last', 'tags' => ['pear']]));
        $state['languages'][$main] = $expected('Item at last', ['pear'], [$place, $kept], 'Another', $sums[1], 'place/item-at-last');
        $this->agree('the item at last', $state, $first, $second, 'read', $item);
        if ($copy !== null) {
            $before = $this->readDatabase();
            $this->step("$a removes the copy", $first, [$copy], $keyword, static fn () => $first->remove($copy));
            $this->agree('the removed copy', null, $first, $second, 'read', $copy);
            $this->reportLeft("$a removed content $copy", $before, $copy);
        }
        $before = $this->readDatabase();
        $this->step("$b removes what $a has made", $second, [$inside], $keyword, static fn () => $second->remove($inside));
        $this->agree('the removed content', null, $first, $second, 'read', $inside);
        $this->reportLeft("$b removed content $inside", $before, $inside);
        $this->agree('the item after all', $state, $first, $second, 'read', $item);
        $this->agree('the password after all', true, $first, $second, 'checkPassword', 'trial_user', 'Trial-Passw0rd-3');
    }

    /**
     * @param int[]|null $owners the content the step changes; null: the one it makes
     * @param Closure(): mixed $work
     */
    private function step(string $name, ExponentialCalls|PlatformCalls $side, ?array $owners, string $allowed, Closure $work): mixed
    {
        $before = $this->readDatabase();
        $answer = null;
        try {
            $answer = $work();
        } catch (Throwable $e) {
            $this->fault("$name: " . $e);
        }
        $result = $this->comparison->compare(
            $side::NAME,
            $before,
            $this->readDatabase(),
            $owners ?? (is_int($answer) ? [$answer] : []),
            $allowed
        );
        $this->report['compared'] += $result['compared'];
        $this->report['log'][] = sprintf(
            '%s: %d documents compared, %d the same, %d changed, %d removed; %d added',
            $name,
            $result['compared'],
            $result['same'],
            $result['changed'],
            $result['removed'],
            $result['added']
        );
        if ($result['compared'] === 0 && $before !== []) {
            $this->fault("$name: nothing was compared");
        }
        foreach ($result['faults'] as $fault) {
            $this->fault("$name: $fault");
        }

        return $answer;
    }

    private function agree(
        string $name,
        mixed $expected,
        ExponentialCalls|PlatformCalls $first,
        ExponentialCalls|PlatformCalls $second,
        string $method,
        mixed ...$arguments
    ): void {
        foreach ([$first, $second] as $side) {
            try {
                $this->check($side::NAME . " reads $name", $expected, $side->$method(...$arguments));
            } catch (Throwable $e) {
                $this->fault($side::NAME . " reads $name: " . $e);
            }
        }
    }

    private function check(string $name, mixed $expected, mixed $actual, bool $inAnyOrder = false): void
    {
        ++$this->report['checks'];
        if ($inAnyOrder) {
            sort($expected);
            sort($actual);
        }
        if (self::sortKeys($expected) !== self::sortKeys($actual)) {
            $this->fault("$name: expected " . json_encode($expected, JSON_UNESCAPED_SLASHES) . ', is ' . json_encode($actual, JSON_UNESCAPED_SLASHES));
        }
    }

    private static function sortKeys(mixed $value): mixed
    {
        if (!is_array($value)) {
            return $value;
        }
        if (!array_is_list($value)) {
            ksort($value);
        }

        return array_map(self::sortKeys(...), $value);
    }

    private function read(ExponentialCalls|PlatformCalls $side, int $id): ?array
    {
        try {
            return $side->read($id);
        } catch (Throwable $e) {
            $this->fault($side::NAME . " reads $id: " . $e);

            return null;
        }
    }

    private function reportLeft(string $name, array $before, int $owner): void
    {
        $stored = $this->readDatabase();
        $left = Comparison::findOwned($stored, Comparison::getMap($before, $stored), $owner);
        if ($left !== []) {
            $this->report['notes'][] = "$name, and left: " . implode('; ', $left);
        }
    }

    private function fault(string $text): void
    {
        $this->report['faults'][] = substr($text, 0, 3000);
    }

    private function readDatabase(): array
    {
        return Comparison::read(new Manager(self::URL), $this->database);
    }

    /**
     * @return Closure(class-string): object
     */
    private function restart(): Closure
    {
        self::ensureKernelShutdown();
        self::bootKernel();
        self::getContainer()->get(FlysystemTestAdapterInterface::class)->useRealFileSystem(true);

        return static fn (string $class): object => self::getServiceByClassName($class);
    }

    private function install(string $url): string
    {
        $process = new Process(
            [PHP_BINARY, __DIR__ . '/console.php', 'exponential:install', 'exponential-oss', '--skip-indexing', '--no-interaction'],
            null,
            ['DATABASE_URL' => $url],
            null,
            600
        );
        $process->run();
        $output = trim($process->getOutput() . $process->getErrorOutput());
        $this->report['log'][] = 'exponential:install exponential-oss: ' . preg_replace('/\s+/', ' ', $output);
        if (!$process->isSuccessful()) {
            throw new RuntimeException('The platform was not installed: ' . $output);
        }

        return $output;
    }

    private function makePicture(string $name, int $size): string
    {
        $path = sys_get_temp_dir() . "/trial-$name.png";
        $image = imagecreatetruecolor($size, $size);
        self::assertNotFalse($image);
        imagefill($image, 0, 0, (int)imagecolorallocate($image, $size, 90, 160));
        imagepng($image, $path);

        return $path;
    }

    private function writeReport(string $installer): void
    {
        $directory = (string)getenv('TRIAL_REPORT_DIR') ?: sys_get_temp_dir();
        file_put_contents("$directory/$installer.json", json_encode(
            $this->report,
            JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE
        ));
        fwrite(STDERR, sprintf(
            "\n== %s: %d documents compared in %d steps, %d readings checked, %d faults\n%s\n-- faults\n%s\n-- notes\n%s\n",
            $installer,
            $this->report['compared'],
            count($this->report['log']),
            $this->report['checks'],
            count($this->report['faults']),
            implode("\n", $this->report['log']),
            implode("\n", $this->report['faults']),
            implode("\n", $this->report['notes'])
        ));
    }
}
