<?php

declare(strict_types=1);

namespace App\EventSubscriber;

use eZ\Publish\Core\MVC\Legacy\Event\PreBuildKernelEvent;
use eZ\Publish\Core\MVC\Legacy\LegacyEvents;
use Ibexa\Contracts\Core\SiteAccess\ConfigResolverInterface;
use Symfony\Component\EventDispatcher\EventSubscriberInterface;
use Symfony\Component\HttpFoundation\RequestStack;

/**
 * An address of the site that nobody knows answers 404 instead of Exponential's sign-in page.
 *
 * What the Platform cannot match goes to Exponential, which asks a visitor to sign in (site.ini [SiteAccessSettings]
 * RequireUserLogin) before it looks whether the address exists. If no module has the name of the first path element,
 * this switches that one name off for the request (site.ini [SiteAccessRules]). Nothing else changes: existing
 * modules, those of a project included, answer as before, the rules of a project stay in force, and the addresses
 * Exponential translates itself are translated before the rules are read.
 *
 * The directories are read whenever a kernel of Exponential is built for a request. A stored list would hide the
 * modules of an extension that is installed after the cache was built. A directory of modules that a project adds with module.ini [ModuleSettings] ModuleRepositories[] has to be added to isModule().
 */
final class LegacyUnknownAddressSubscriber implements EventSubscriberInterface
{
    private const string RULES = 'site.ini/SiteAccessRules/Rules';

    public function __construct(
        private readonly ConfigResolverInterface $configResolver,
        private readonly RequestStack $requestStack,
        private readonly string $legacyRootDir,
    ) {
    }

    public static function getSubscribedEvents(): array
    {
        // After the settings of the bridge (128) and of LegacyInjectedSettingsSubscriber (64)
        return [
            LegacyEvents::PRE_BUILD_LEGACY_KERNEL => ['onPreBuildKernel', 32],
        ];
    }

    public function onPreBuildKernel(PreBuildKernelEvent $event): void
    {
        $request = $this->requestStack->getCurrentRequest();
        if ($request === null || $this->configResolver->getParameter('legacy_mode')) {
            return;
        }

        $path = rawurldecode((string) $request->attributes->get('semanticPathinfo', $request->getPathInfo()));
        $name = explode('/', ltrim($path, '/'), 2)[0];
        // ";" separates the parts of a rule
        if ($name === '' || str_contains($name, ';') || $this->isModule($name)) {
            return;
        }

        $settings = (array) $event->getParameters()->get('injected-merge-settings', []);
        $settings[self::RULES] = [...($settings[self::RULES] ?? []), 'access;disable', 'module;' . $name];
        $event->getParameters()->set('injected-merge-settings', $settings);
    }

    private function isModule(string $name): bool
    {
        $directories = [
            $this->legacyRootDir . '/kernel',
            $this->legacyRootDir . '/kernel/private/modules',
            ...(glob($this->legacyRootDir . '/extension/*/modules', GLOB_ONLYDIR) ?: []),
        ];
        foreach ($directories as $directory) {
            if (is_file($directory . '/' . $name . '/module.php')) {
                return true;
            }
        }

        return false;
    }
}
