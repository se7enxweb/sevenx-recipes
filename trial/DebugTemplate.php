<?php

declare(strict_types=1);

namespace Netgen\Bundle\SiteBundle\Templating\Twig;

use Symfony\Component\Filesystem\Filesystem;
use Throwable;
use Twig\Source;
use Twig\Template;

use function dirname;
use function getcwd;
use function mb_stripos;
use function mb_substr;
use function mb_trim;
use function ob_end_clean;
use function ob_get_clean;
use function ob_get_level;
use function ob_start;
use function preg_replace;
use function str_contains;
use function str_ends_with;

/**
 * Meant to be used as a Twig base template class.
 *
 * Wraps the yield method to:
 * - Inject debug info into template to be able to see in the markup which one is used
 */
class DebugTemplate extends Template
{
    private Filesystem $fileSystem;

    public function yield(array $context, array $blocks = []): iterable
    {
        $this->fileSystem = $this->fileSystem ?? new Filesystem();

        // Get parent result to be able to insert template name as HTML comments if applicable.
        // Layout template name will only appear at the end, to avoid potential quirks with old browsers
        // when comments appear before doctype declaration.
        $templateResult = $this->collect(parent::yield($context, $blocks));

        // A template which was not read from a file, e.g. one of the legacy kernel, has no path
        $templatePath = $this->getSourceContext()->getPath();
        $templateName = $templatePath !== ''
            ? mb_trim($this->fileSystem->makePathRelative($templatePath, dirname((string) getcwd())), '/')
            : '';
        $isHtmlTemplate = str_ends_with($templateName, 'html.twig');
        $templateName = $isHtmlTemplate ? $templateName . ' (' . $this->getSourceContext()->getName() . ')' : $templateName;

        // Display start template comment, if applicable.
        if ($isHtmlTemplate) {
            if (str_contains(mb_trim($templateResult), '<!doctype')) {
                $templateResult = (string) preg_replace(
                    '#(<!doctype[^>]+>)#im',
                    "$1\n<!-- START " . $templateName . ' -->',
                    $templateResult,
                );
            } else {
                yield "\n<!-- START " . $templateName . " -->\n";
            }
        }

        // Display stop template comment after result, if applicable.
        if ($isHtmlTemplate) {
            if (str_contains($templateResult, '</body>')) {
                $bodyPos = (int) mb_stripos($templateResult, '</body>');

                // Add layout template name before </body>, to avoid display quirks in some browsers.
                yield mb_substr($templateResult, 0, $bodyPos)
                     . "\n<!-- STOP " . $templateName . " -->\n"
                     . mb_substr($templateResult, $bodyPos);
            } else {
                yield $templateResult;

                yield "\n<!-- STOP " . $templateName . " -->\n";
            }
        } else {
            yield $templateResult;
        }
    }

    /**
     * Returns everything the template gives out, in the right order.
     *
     * With the option "use_yield" off, some parts are not yielded but printed directly, for example a component with
     * content. Without a buffer they would appear before the page.
     */
    private function collect(iterable $parts): string
    {
        $level = ob_get_level();
        ob_start();

        try {
            foreach ($parts as $part) {
                echo $part;
            }

            return (string) ob_get_clean();
        } catch (Throwable $t) {
            while (ob_get_level() > $level) {
                ob_end_clean();
            }

            throw $t;
        }
    }

    public function getTemplateName(): string
    {
        return '';
    }

    public function getSourceContext(): Source
    {
        return new Source('', '');
    }

    public function getDebugInfo(): array
    {
        return [];
    }

    protected function doDisplay(array $context, array $blocks = []): iterable
    {
        return [];
    }
}
