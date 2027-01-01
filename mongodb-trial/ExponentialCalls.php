<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial;

use RuntimeException;
use Symfony\Component\Process\Process;

/**
 * Every call is a process of its own, as a request is. See ExponentialSide.php for the methods.
 */
final readonly class ExponentialCalls
{
    public const string NAME = 'Exponential';

    public function __construct(
        private string $directory,
        private string $database,
        private string $mount
    ) {}

    /**
     * @param array<mixed> $arguments
     */
    public function __call(string $name, array $arguments): mixed
    {
        $process = new Process([PHP_BINARY, '-d', 'memory_limit=1G', __DIR__ . '/ExponentialSide.php', $this->directory]);
        $process->setInput(json_encode([
            'server' => '127.0.0.1',
            'port' => '27017',
            'database' => $this->database,
            'mount' => $this->mount,
            'steps' => [[$name, ...$arguments]],
        ], JSON_THROW_ON_ERROR));
        $process->setTimeout(300);
        $process->run();
        $parts = explode("\n=====\n", $process->getOutput());
        $noise = trim($parts[0] . $process->getErrorOutput());
        if (!$process->isSuccessful() || count($parts) !== 2 || $noise !== '') {
            throw new RuntimeException("Exponential, $name: " . $process->getOutput() . $process->getErrorOutput());
        }

        return json_decode($parts[1], true, 512, JSON_THROW_ON_ERROR)[0];
    }
}
