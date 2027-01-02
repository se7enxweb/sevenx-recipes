<?php

declare(strict_types=1);

namespace App\EventSubscriber;

use Symfony\Component\EventDispatcher\EventSubscriberInterface;
use Symfony\Component\HttpKernel\Event\ResponseEvent;
use Symfony\Component\HttpKernel\KernelEvents;

/** Only for the trial: says which view answered. */
final class TrialHeaderSubscriber implements EventSubscriberInterface
{
    public static function getSubscribedEvents(): array
    {
        return [KernelEvents::RESPONSE => ['onResponse', -2000]];
    }

    public function onResponse(ResponseEvent $event): void
    {
        if ($event->isMainRequest()) {
            $attributes = $event->getRequest()->attributes;
            $controller = $attributes->get('_controller');
            $event->getResponse()->headers->set('X-Trial-Kernel', class_exists(\eZ\Publish\Core\MVC\Legacy\Kernel::class, false) && \eZ\Publish\Core\MVC\Legacy\Kernel::hasInstance() ? 'yes' : 'no');
            $event->getResponse()->headers->set('X-Trial', ($attributes->get('_route') ?? '-') . ' ' . (is_string($controller) ? $controller : '-') . ' ' . ($attributes->get('locationId') ?? '-'));
        }
    }
}
