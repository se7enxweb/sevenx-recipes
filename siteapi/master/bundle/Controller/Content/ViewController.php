<?php

declare(strict_types=1);

namespace Netgen\Bundle\IbexaSiteApiBundle\Controller\Content;

use Ibexa\Core\MVC\Symfony\Controller\Controller;
use Netgen\Bundle\IbexaSiteApiBundle\View\ContentView;
use Symfony\Component\HttpKernel\Attribute\AsController;

/**
 * This controller provides the content view feature.
 */
#[AsController]
class ViewController extends Controller
{
    /**
     * This is the default view action or a ContentView object.
     *
     * It doesn't do anything by itself: the returned View object is rendered by the ViewRendererListener
     * into an HttpFoundation Response.
     *
     * This action can be selectively replaced by a custom action by content_view
     * configuration. Custom actions can add parameters to the view and customize the Response the View will be
     * converted to. They may also bypass the ViewRenderer by returning an HttpFoundation Response.
     *
     * Cache is in both cases handled by the CacheViewResponseListener.
     */
    public function viewAction(ContentView $view): ContentView
    {
        return $view;
    }

    /**
     * Embed a Content.
     * Behaves mostly like viewAction(), but with specific content load permission handling.
     */
    /** @noinspection PhpUnused */
    public function embedAction(ContentView $view): ContentView
    {
        return $view;
    }
}
