<?php

declare(strict_types=1);

namespace App\Trial;

use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\Response;

/** Only for the trial: code of a project that asks for the address router under its old name, within a request. */
final class OldRouter
{
    public function __construct(private readonly object $router)
    {
    }

    public function show(Request $request): Response
    {
        $lines = [$this->router::class];
        foreach (explode(',', (string) $request->query->get('paths')) as $path) {
            try {
                $match = $this->router->matchRequest(Request::create('http://127.0.0.1' . $path));
                $lines[] = "found $path: location {$match['locationId']}, address " . $this->router->generate('ibexa.url.alias', ['locationId' => (int) $match['locationId']]);
            } catch (\Throwable $e) {
                $lines[] = "not found $path: " . $e::class;
            }
        }

        return new Response(implode("\n", $lines) . "\n", 200, ['Content-Type' => 'text/plain']);
    }
}
