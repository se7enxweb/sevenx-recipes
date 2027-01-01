<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial;

use Doctrine\Bundle\MigrationsBundle\DoctrineMigrationsBundle;
use Ibexa\Bundle\DoctrineMigrations\IbexaDoctrineMigrationsBundle;
use Ibexa\Bundle\DoctrineSchema\DoctrineSchemaBundle;
use Ibexa\Bundle\RepositoryInstaller\IbexaRepositoryInstallerBundle;
use Ibexa\Contracts\Core\Test\IbexaTestKernel;
use Ibexa\Core\FieldType\FieldType;
use Ibexa\Core\FieldType\TextBlock;
use Ibexa\Core\Persistence\Legacy\Content\FieldValue\Converter\TextBlockConverter;
use Symfony\Component\Config\Loader\LoaderInterface;
use Symfony\Component\DependencyInjection\ChildDefinition;
use Symfony\Component\DependencyInjection\ContainerBuilder;
use Symfony\Component\DependencyInjection\Definition;

/**
 * A project that shares the database and the files of the Exponential in EXPONENTIAL_DIR.
 */
final class TrialKernel extends IbexaTestKernel
{
    public function registerBundles(): iterable
    {
        yield from parent::registerBundles();

        yield new DoctrineSchemaBundle();
        yield new IbexaRepositoryInstallerBundle();
        yield new DoctrineMigrationsBundle();
        yield new IbexaDoctrineMigrationsBundle();
    }

    public function registerContainerConfiguration(LoaderInterface $loader): void
    {
        parent::registerContainerConfiguration($loader);

        $loader->load(static function (ContainerBuilder $container): void {
            $container->setParameter('webroot_dir', (string)getenv('EXPONENTIAL_DIR'));
        });
    }

    protected function loadConfiguration(LoaderInterface $loader): void
    {
        parent::loadConfiguration($loader);

        $loader->load(static function (ContainerBuilder $container): void {
            $container->loadFromExtension('ibexa', [
                'shared_database' => ['opaque_field_types' => ['ezinisetting', 'ezpackage', 'ezxmltext']],
                'system' => ['default' => [
                    'cache_service_name' => 'ibexa.cache_pool.none',
                    'languages' => ['eng-US', 'eng-GB', 'ger-DE'],
                    'var_dir' => 'var',
                    'storage_dir' => 'storage',
                ]],
            ]);
        });
    }

    /**
     * The content types of the start data have rich text, which is in a package of its own. Plain text stands for it.
     */
    protected function loadServices(LoaderInterface $loader): void
    {
        parent::loadServices($loader);

        $loader->load(static function (ContainerBuilder $container): void {
            $alias = ['alias' => 'ibexa_richtext'];
            $container->setDefinition('test.rich_text.type', (new ChildDefinition(FieldType::class))
                ->setClass(TextBlock\Type::class)
                ->addTag('ibexa.field_type', $alias + ['legacy_alias' => 'ezrichtext']));
            $container->setDefinition('test.rich_text.converter', (new Definition(TextBlockConverter::class))
                ->addTag('ibexa.field_type.storage.legacy.converter', $alias));
            $container->setDefinition('test.rich_text.search_field', (new Definition(TextBlock\SearchField::class))
                ->addTag('ibexa.field_type.indexable', $alias));
        });
    }

    public function getCacheDir(): string
    {
        return sys_get_temp_dir() . '/mongodb-trial/cache' . md5((string)getenv('DATABASE_URL'));
    }

    public function getBuildDir(): string
    {
        return sys_get_temp_dir() . '/mongodb-trial/build' . md5((string)getenv('DATABASE_URL'));
    }
}
