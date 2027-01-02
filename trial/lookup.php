<?php

/** Time of the look for the first word of an address, in a process of its own: lookup.php <project> <word> */

declare(strict_types=1);

[, $root, $word] = $argv;
require $root . '/vendor/autoload.php';
$configResolver = new class() implements Ibexa\Contracts\Core\SiteAccess\ConfigResolverInterface {
    public function getParameter(string $paramName, ?string $namespace = null, ?string $scope = null): mixed
    {
        return false;
    }

    public function hasParameter(string $paramName, ?string $namespace = null, ?string $scope = null): bool
    {
        return true;
    }

    public function setDefaultNamespace(string $defaultNamespace): void
    {
    }

    public function getDefaultNamespace(): string
    {
        return '';
    }
};
$request = Symfony\Component\HttpFoundation\Request::create('http://127.0.0.1/' . $word);
$request->attributes->set('siteaccess', new Ibexa\Core\MVC\Symfony\SiteAccess('fh_eng', 'default'));
$stack = new Symfony\Component\HttpFoundation\RequestStack();
$stack->push($request);
$mapper = new eZ\Bundle\EzPublishLegacyBundle\LegacyMapper\UnknownAddress($configResolver, $stack, $root . '/ezpublish_legacy');
$parameters = new Symfony\Component\HttpFoundation\ParameterBag();
$event = new eZ\Publish\Core\MVC\Legacy\Event\PreBuildKernelEvent($parameters);
$start = hrtime(true);
$mapper->onBuildKernel($event);
printf("%.3f %s\n", (hrtime(true) - $start) / 1e6, $parameters->has('injected-merge-settings') ? 'unknown' : 'module');
