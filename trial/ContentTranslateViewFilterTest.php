<?php

/**
 * @copyright Copyright (C) Ibexa AS. All rights reserved.
 * @license For full copyright and license information view LICENSE file distributed with this source code.
 */
declare(strict_types=1);

namespace Ibexa\Tests\AdminUi\View\Filter;

use Ibexa\AdminUi\Form\Data\ContentTranslationData;
use Ibexa\AdminUi\View\Filter\ContentTranslateViewFilter;
use Ibexa\ContentForms\Form\Type\Content\BaseContentType;
use Ibexa\ContentForms\Form\Type\Content\ContentEditType;
use Ibexa\Contracts\Core\Repository\ContentService;
use Ibexa\Contracts\Core\Repository\ContentTypeService;
use Ibexa\Contracts\Core\Repository\LanguageService;
use Ibexa\Contracts\Core\Repository\Values\Content\ContentInfo;
use Ibexa\Contracts\Core\Repository\Values\Content\Language;
use Ibexa\Core\MVC\Symfony\Locale\UserLanguagePreferenceProviderInterface;
use Ibexa\Core\MVC\Symfony\View\Event\FilterViewBuilderParametersEvent;
use Ibexa\Core\Repository\Values\Content\Content;
use Ibexa\Core\Repository\Values\Content\VersionInfo;
use Ibexa\Core\Repository\Values\ContentType\ContentType;
use Ibexa\Core\Repository\Values\ContentType\FieldDefinitionCollection;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;
use Symfony\Component\Form\FormFactoryInterface;
use Symfony\Component\Form\FormInterface;
use Symfony\Component\HttpFoundation\ParameterBag;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\OptionsResolver\OptionsResolver;

final class ContentTranslateViewFilterTest extends TestCase
{
    /**
     * @return iterable<string, array{string|null}>
     */
    public static function provideBaseLanguages(): iterable
    {
        yield 'with a base language' => ['eng-GB'];
        yield 'without a base language' => [null];
    }

    /**
     * The options are resolved by the form types themselves, so a missing required option fails here too.
     */
    #[DataProvider('provideBaseLanguages')]
    public function testFormIsCreatedWithAllRequiredOptions(?string $baseLanguageCode): void
    {
        $contentType = new ContentType(['id' => 2, 'fieldDefinitions' => new FieldDefinitionCollection()]);
        $contentService = $this->createMock(ContentService::class);
        $contentService->method('loadContent')->willReturn(new Content([
            'versionInfo' => new VersionInfo(['contentInfo' => new ContentInfo(['id' => 41, 'mainLanguageCode' => 'eng-GB'])]),
            'contentType' => $contentType,
            'internalFields' => [],
        ]));
        $contentTypeService = $this->createMock(ContentTypeService::class);
        $contentTypeService->method('loadContentType')->willReturn($contentType);
        $languageService = $this->createMock(LanguageService::class);
        $languageService->method('loadLanguage')->willReturnCallback(
            static fn (string $languageCode): Language => new Language(['languageCode' => $languageCode])
        );
        $form = $this->createMock(FormInterface::class);
        $form->method('handleRequest')->willReturnSelf();

        $resolved = [];
        $formFactory = $this->createMock(FormFactoryInterface::class);
        $formFactory->expects(self::once())->method('create')->willReturnCallback(
            static function (string $type, mixed $data, array $options) use (&$resolved, $form): FormInterface {
                self::assertSame(ContentEditType::class, $type);
                $resolver = new OptionsResolver();
                (new BaseContentType())->configureOptions($resolver);
                (new ContentEditType())->configureOptions($resolver);
                $resolved = $resolver->resolve($options) + ['data' => $data];

                return $form;
            }
        );

        $request = new Request([], [], [
            'contentId' => 41,
            'toLanguageCode' => 'ger-DE',
            'fromLanguageCode' => $baseLanguageCode,
        ]);
        $parameters = new ParameterBag([
            '_controller' => 'Ibexa\Bundle\AdminUi\Controller\ContentEditController::translateAction',
        ]);

        (new ContentTranslateViewFilter(
            $contentService,
            $languageService,
            $contentTypeService,
            $formFactory,
            $this->createMock(UserLanguagePreferenceProviderInterface::class)
        ))->handleContentTranslateForm(new FilterViewBuilderParametersEvent($parameters, $request));

        self::assertSame($form, $parameters->get('form'));
        self::assertInstanceOf(ContentTranslationData::class, $resolved['data']);
        self::assertSame($resolved['data'], $resolved['struct']);
        self::assertSame('ger-DE', $resolved['languageCode']);
    }
}
