<?php

declare(strict_types=1);

namespace App\Trial;

use Symfony\Component\HttpFoundation\Request;

/** Only for the trial: code of a project that asks for the address router under its old name. */
final class OldRouter
{
    public function __construct(private readonly object $router)
    {
    }

    public function check(string $path, int $locationId): string
    {
        return $this->router::class . ', ' . $this->router->matchRequest(Request::create('http://127.0.0.1' . $path))['locationId']
            . ', ' . $this->router->generate('ibexa.url.alias', ['locationId' => $locationId]);
    }
}
