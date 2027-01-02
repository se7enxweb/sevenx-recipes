<?php

/** oldrouter.php <project> <address in the whole tree> <location>: uses the router under its old name */

declare(strict_types=1);

$root = $argv[1];
chdir($root);
require $root . '/vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv($root . '/.env');
$kernel = new App\Kernel((string) $_SERVER['APP_ENV'], false);
$kernel->boot();
try {
    echo 'the router under its old name: ', $kernel->getContainer()->get(App\Trial\OldRouter::class)->check($argv[2], (int) $argv[3]), "\n";
} catch (Throwable $e) {
    echo 'WRONG: the router under its old name: ', $e::class, ': ', $e->getMessage(), "\n";
    exit(1);
}
