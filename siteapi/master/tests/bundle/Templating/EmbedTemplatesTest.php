<?php

declare(strict_types=1);

namespace Netgen\Bundle\IbexaSiteApiBundle\Tests\Templating;

use Netgen\Bundle\IbexaSiteApiBundle\Controller\Content\ViewController;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;
use Symfony\Bridge\Twig\Extension\HttpKernelExtension;
use Symfony\Bridge\Twig\Extension\HttpKernelRuntime;
use Symfony\Component\DependencyInjection\Container;
use Symfony\Component\EventDispatcher\EventDispatcher;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\RequestStack;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpKernel\Controller\ContainerControllerResolver;
use Symfony\Component\HttpKernel\Fragment\FragmentHandler;
use Symfony\Component\HttpKernel\Fragment\InlineFragmentRenderer;
use Symfony\Component\HttpKernel\HttpKernel;
use Twig\Environment;
use Twig\Loader\FilesystemLoader;
use Twig\RuntimeLoader\FactoryRuntimeLoader;
use Twig\TwigFilter;
use Twig\TwigFunction;

use function dirname;
use function sprintf;

/**
 * Renders the templates with the controller resolver of Symfony: it has to find the controller they name.
 *
 * @internal
 */
final class EmbedTemplatesTest extends TestCase
{
    #[DataProvider('provideTemplates')]
    public function testTemplateRendersTheEmbeddedContent(string $template, string $service): void
    {
        $request = new Request(attributes: ['viewType' => 'embed']);
        $requestStack = new RequestStack();
        $requestStack->push($request);

        $twig = $this->createTwig($requestStack, $service);
        $twig->addGlobal('app', ['request' => $request]);
        $twig->addGlobal('ibexa', [
            'configResolver' => new class {
                public function getParameter(string $name): bool
                {
                    return false;
                }
            },
        ]);

        $html = $twig->render($template, [
            'embedParams' => ['id' => 42, 'viewType' => 'embed'],
            'content' => ['id' => 42, 'innerContent' => 42],
            'location' => ['id' => 42, 'innerLocation' => 42],
        ]);

        self::assertStringContainsString(sprintf('%s rendered as embed', $service), $html);
    }

    public static function provideTemplates(): iterable
    {
        foreach (['content', 'content_inline', 'location', 'location_inline'] as $name) {
            yield 'rich text, ' . $name => [
                sprintf('default/field_type/ezrichtext/embed/%s.html.twig', $name),
                'ng_content',
            ];
        }

        yield 'fallback to Site API' => ['content_view_fallback/to_site_api/embed.html.twig', 'ng_content'];
        yield 'fallback to the Platform' => ['content_view_fallback/to_ibexa/embed.html.twig', 'ibexa_content'];
    }

    /**
     * A block that is included with ESI renders its embedded content inside a fragment. There, Symfony runs only
     * controllers that are marked as such.
     */
    public function testTheControllerIsAllowedInFragments(): void
    {
        $container = new Container();
        $container->set('ng_content', new ViewController($container));

        $controller = (new ContainerControllerResolver($container))->getController(
            new Request(attributes: [
                '_controller' => 'ng_content::embedAction',
                '_check_controller_is_allowed' => true,
            ]),
        );

        self::assertIsArray($controller);
        self::assertInstanceOf(ViewController::class, $controller[0]);
    }

    private function createTwig(RequestStack $requestStack, string $service): Environment
    {
        $container = new Container();
        $container->set($service, new class($service) {
            public function __construct(private readonly string $service) {}

            public function embedAction(string $viewType): Response
            {
                return new Response(sprintf('%s rendered as %s', $this->service, $viewType));
            }
        });

        $kernel = new HttpKernel(new EventDispatcher(), new ContainerControllerResolver($container), $requestStack);
        $fragmentHandler = new FragmentHandler($requestStack, [new InlineFragmentRenderer($kernel)], true);

        $twig = new Environment(
            new FilesystemLoader(dirname(__DIR__, 3) . '/bundle/Resources/views'),
            ['strict_variables' => true],
        );
        $twig->addExtension(new HttpKernelExtension());
        $twig->addRuntimeLoader(
            new FactoryRuntimeLoader([
                HttpKernelRuntime::class => static fn (): HttpKernelRuntime => new HttpKernelRuntime($fragmentHandler),
            ]),
        );
        $twig->addFilter(new TwigFilter('ibexa_data_attributes_serialize', static fn (): string => ''));
        foreach (['fos_httpcache_tag', 'ng_view_content_embedded', 'ng_ibexa_view_content_embedded'] as $name) {
            $twig->addFunction(new TwigFunction($name, static fn (): string => ''));
        }

        return $twig;
    }
}
