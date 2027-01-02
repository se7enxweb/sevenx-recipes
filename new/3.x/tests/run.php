<?php

/**
 * The bundle's tests, without a database and without a Platform installation: php tests/run.php
 *
 * Autoload: vendor/autoload.php, or the file named by CUSTOM_TAGS_AUTOLOAD (symfony/yaml, symfony/console,
 * symfony/config, symfony/dependency-injection, symfony/http-kernel and twig/twig are enough).
 * Prints PASS/FAIL per check and exits 1 when any check fails.
 *
 * @copyright Copyright (C) 1998 - 2026 Exponential Foundation and 7x; All rights reserved.
 * @license GNU General Public License v2.0 (or any later version)
 */

$root = dirname( __DIR__ );
require getenv( 'CUSTOM_TAGS_AUTOLOAD' ) ?: $root . '/vendor/autoload.php';
spl_autoload_register( function ( $class ) use ( $root )
{
    $prefix = 'Exponential\\Platform\\CustomTags\\';
    if ( strpos( $class, $prefix ) === 0 )
    {
        $file = $root . '/src/' . str_replace( '\\', '/', substr( $class, strlen( $prefix ) ) ) . '.php';
        if ( is_file( $file ) )
        {
            require $file;
        }
    }
} );

use Exponential\Platform\CustomTags\Config\RichTextConfigBuilder;
use Exponential\Platform\CustomTags\Consent\ConsentFacade;
use Exponential\Platform\CustomTags\Consent\VideoFacade;
use Exponential\Platform\CustomTags\DependencyInjection\ExponentialPlatformCustomTagsExtension;
use Exponential\Platform\CustomTags\Draft\DraftGenerator;
use Exponential\Platform\CustomTags\Generation;
use Exponential\Platform\CustomTags\Library\Attribute;
use Exponential\Platform\CustomTags\Library\Definition;
use Exponential\Platform\CustomTags\Library\Library;
use Exponential\Platform\CustomTags\Library\LibraryLoader;
use Exponential\Platform\CustomTags\Manifest\Manifest;
use Exponential\Platform\CustomTags\Media\MediaResolver;
use Exponential\Platform\CustomTags\Parity\Exceptions;
use Exponential\Platform\CustomTags\Parity\ParityChecker;
use Exponential\Platform\CustomTags\Translation\LabelTableLoader;
use Exponential\Platform\CustomTags\Translation\XliffCatalogue;
use Exponential\Platform\CustomTags\Twig\CustomTagsExtension;
use Exponential\Platform\CustomTags\Validation\DocumentValidator;
use Symfony\Component\DependencyInjection\ContainerBuilder;
use Symfony\Component\Yaml\Yaml;

$failures = 0;
$checks = 0;
$check = function ( $name, $condition, $detail = '' ) use ( &$failures, &$checks )
{
    $checks++;
    if ( $condition )
    {
        echo "PASS $name\n";
        return;
    }
    $failures++;
    echo "FAIL $name" . ( $detail !== '' ? " -- $detail" : '' ) . "\n";
};
$throws = function ( callable $callable )
{
    try
    {
        $callable();
    }
    catch ( \InvalidArgumentException $e )
    {
        return $e->getMessage();
    }
    return null;
};

$libraryDir = $root . '/src/Resources/config/library';
$library = LibraryLoader::load( array( $libraryDir ) );
$manifest = Manifest::fromFile( $root . '/tests/fixtures/kernel-manifest.json' );

// --- Attribute -----------------------------------------------------------------------------------------------
$number = new Attribute( 'n', array( 'type' => 'number', 'min' => 0, 'max' => 10 ) );
$check( 'AT-01 number in range', $number->validate( '5' ) === null );
$check( 'AT-01 number below min', $number->validate( '-1' ) !== null );
$check( 'AT-01 number above max', $number->validate( '11' ) !== null );
$check( 'AT-01 not a number', $number->validate( 'x' ) !== null );
$check( 'AT-02 empty optional is fine', $number->validate( '' ) === null );
$required = new Attribute( 'r', array( 'type' => 'text', 'required' => true, 'max' => 3 ) );
$check( 'AT-02 empty required fails', $required->validate( '' ) !== null );
$check( 'AT-03 text length counts characters, not bytes', $required->validate( 'äöü' ) === null && $required->validate( 'äöüß' ) !== null );
$url = new Attribute( 'u', array( 'type' => 'url', 'schemes' => array( 'https' ) ) );
$check( 'AT-04 https allowed', $url->validate( 'https://example.com/' ) === null );
$check( 'AT-04 scheme check is case-insensitive', $url->validate( 'JavaScript:alert(1)' ) !== null && $url->validate( 'HTTPS://example.com' ) === null );
$check( 'AT-04 protocol-relative refused', $url->validate( '//evil.example' ) !== null );
$check( 'AT-04 control characters refused', $url->validate( "java\tscript:alert(1)" ) !== null );
$check( 'AT-04 internal links allowed', $url->validate( 'ezlocation://42' ) === null && $url->validate( 'eznode://42' ) === null );
$select = new Attribute( 's', array( 'type' => 'select', 'options' => 'a;b' ) );
$check( 'AT-05 select options from a ; list', $select->options() === array( 'a', 'b' ) && $select->validate( 'b' ) === null && $select->validate( 'c' ) !== null );
$check( 'AT-05 select needs options', $throws( function () { new Attribute( 's', array( 'type' => 'select' ) ); } ) !== null );
$check( 'AT-06 unknown type refused', $throws( function () { new Attribute( 'x', array( 'type' => 'blob' ) ); } ) !== null );
$check( 'AT-07 boolean', ( new Attribute( 'b', array( 'type' => 'boolean' ) ) )->validate( 'maybe' ) !== null );
$check( 'AT-07 date', ( new Attribute( 'd', array( 'type' => 'date' ) ) )->validate( '2026-12-26' ) === null
                      && ( new Attribute( 'd', array( 'type' => 'date' ) ) )->validate( '26.12.2026' ) !== null );
$check( 'AT-07 node takes location ids', ( new Attribute( 'l', array( 'type' => 'node' ) ) )->validate( '42' ) === null
                                         && ( new Attribute( 'l', array( 'type' => 'node' ) ) )->validate( 'abc' ) !== null );
$check( 'AT-07 color tokens', ( new Attribute( 'c', array( 'type' => 'color' ) ) )->validate( 'accent' ) === null
                              && ( new Attribute( 'c', array( 'type' => 'color' ) ) )->validate( '#fff' ) !== null );
$check( 'AT-08 pattern', ( new Attribute( 'p', array( 'type' => 'text', 'pattern' => '^[a-z]+$' ) ) )->validate( 'Abc' ) !== null );
$check( 'AT-08 a broken pattern fails closed', ( new Attribute( 'p', array( 'type' => 'text', 'pattern' => '(' ) ) )->validate( 'a' ) !== null );

// --- Definition and Library ----------------------------------------------------------------------------------
$check( 'DF-01 invalid id refused', $throws( function () { new Definition( '1abc', array() ); } ) !== null );
$check( 'DF-01 reserved attribute names refused', $throws( function () { new Definition( 'x', array( 'attributes' => array( 'align' => 'text' ) ) ); } ) !== null );
$check( 'DF-01 contains must be known', $throws( function () { new Definition( 'x', array( 'contains' => 'some' ) ); } ) !== null );
$check( 'DF-01 javascript must be a file name', $throws( function () { new Definition( 'x', array( 'javascript' => array( '../x.js' ) ) ); } ) !== null );
$nest = new Definition( 'n', array( 'contains' => 'inline', 'allowed_children' => array( 'a' ) ) );
$check( 'DF-02 nesting: inline only', !$nest->mayContain( 'a', false ) && $nest->mayContain( 'a', true ) );
$check( 'DF-02 nesting: allowed children', !$nest->mayContain( 'b', true ) );
$check( 'DF-02 nesting: none', !( new Definition( 'n', array( 'contains' => 'none' ) ) )->mayContain( 'a', true ) );
$check( 'LB-01 the bundle library loads', count( $library->definitions() ) >= 3 );
$check( 'LB-02 aliases resolve exactly, case-sensitive', $library->resolve( 'Ausklappbarer_Textabschnitt' ) !== null
                                                       && $library->resolve( 'Ausklappbarer_Textabschnitt' )->id() === 'collapsible_section'
                                                       && $library->resolve( 'ausklappbarer_textabschnitt' ) === null );
$check( 'LB-02 attribute aliases resolve', $library->resolve( 'collapsible_section' )->attribute( 'Name' )->name() === 'title' );
$check( 'LB-03 an alias that is a tag id is refused', $throws( function () { new Library( array( new Definition( 'a', array() ), new Definition( 'b', array( 'aliases' => array( 'a' ) ) ) ) ); } ) !== null );
$check( 'LB-03 a tag defined twice is refused', $throws( function () { new Library( array( new Definition( 'a', array() ), new Definition( 'a', array() ) ) ); } ) !== null );
$small = new Library( array( new Definition( 'a', array( 'in_default_set' => true ) ), new Definition( 'b', array() ), new Definition( 'c', array( 'aliases' => array( 'C_alt' ) ) ) ) );
$check( 'LB-04 default set', $small->offered() === array( 'a' ) );
$check( 'LB-04 all / none', $small->offered( 'all' ) === array( 'a', 'b', 'c' ) && $small->offered( 'none' ) === array() );
$check( 'LB-04 enabled and disabled (aliases too)', $small->offered( 'default', array( 'C_alt' ), array( 'a' ) ) === array( 'c' ) );
$check( 'LB-05 a broken library file names the file', strpos( (string)$throws( function () use ( $root ) {
    $dir = sys_get_temp_dir() . '/exp-ct-' . getmypid();
    @mkdir( $dir );
    file_put_contents( $dir . '/bad.yaml', "tags:\n    '9x': {}\n" );
    try { LibraryLoader::load( array( $dir ) ); } finally { unlink( $dir . '/bad.yaml' ); rmdir( $dir ); }
} ), 'bad.yaml' ) !== false );

// --- Rich text configuration ---------------------------------------------------------------------------------
$builder = new RichTextConfigBuilder( $library, Generation::DESIGN_NAMESPACE, Generation::EDITOR, Attribute::DEFAULT_COLOR_TOKENS );
$customTags = $builder->customTags();
$check( 'RC-01 every tag and alias is configured', isset( $customTags['callout'], $customTags['collapsible_section'], $customTags['video_player'], $customTags['Ausklappbarer_Textabschnitt'] ) );
$check( 'RC-01 template in the design namespace', $customTags['callout']['template'] === Generation::DESIGN_NAMESPACE . '/custom_tags/callout.html.twig' );
$check( 'RC-01 an alias renders with the tag template', $customTags['Ausklappbarer_Textabschnitt']['template'] === $customTags['collapsible_section']['template'] );
$check( 'RC-02 attribute alias names accepted under the alias only', isset( $customTags['Ausklappbarer_Textabschnitt']['attributes']['Name'] )
                                                                   && !isset( $customTags['collapsible_section']['attributes']['Name'] )
                                                                   && $customTags['Ausklappbarer_Textabschnitt']['attributes']['Name']['required'] === false
                                                                   && $customTags['Ausklappbarer_Textabschnitt']['attributes']['title']['required'] === false
                                                                   && $customTags['collapsible_section']['attributes']['title']['required'] === true );
$check( 'RC-03 types map to the five Platform types', $customTags['callout']['attributes']['variant']['type'] === 'choice'
                                                     && $customTags['callout']['attributes']['variant']['choices'] === array( 'info', 'tip', 'warning', 'danger', 'success' )
                                                     && $customTags['video_player']['attributes']['url']['type'] === 'link'
                                                     && $customTags['video_player']['attributes']['start']['type'] === 'number'
                                                     && $customTags['collapsible_section']['attributes']['open']['type'] === 'boolean'
                                                     && $customTags['collapsible_section']['attributes']['open']['default_value'] === false );
$allowed = array( 'string', 'number', 'boolean', 'choice', 'link' );
$onlyKnown = true;
foreach ( $customTags as $entry )
{
    foreach ( $entry['attributes'] as $spec )
    {
        $onlyKnown = $onlyKnown && in_array( $spec['type'], $allowed, true ) && ( $spec['type'] === 'choice' || !isset( $spec['choices'] ) );
    }
}
$check( 'RC-03 only types every line accepts; choices only on choice', $onlyKnown );
$ck = ( new RichTextConfigBuilder( $library, '@ibexadesign', 'ckeditor5', array() ) )->editorSettings( array( 'callout', 'video_player' ) );
$check( 'RC-04 CKEditor 5: custom_tags_group generated', $ck['custom_tags'] === array( 'callout', 'video_player' )
                                                        && array_keys( $ck['toolbar']['custom_tags_group']['buttons'] ) === array( 'callout', 'video_player' ) );
$alloy = ( new RichTextConfigBuilder( $library, '@ezdesign', 'alloyeditor', array() ) )->editorSettings( array( 'callout' ) );
$check( 'RC-04 AlloyEditor: a toolbar per tag', isset( $alloy['toolbars']['callout']['buttons']['ezcustomtagedit'] ) && !isset( $alloy['toolbar'] ) );
$alloy = ( new RichTextConfigBuilder( $library, '@ezdesign', 'alloyeditor', array() ) )->editorSettings( array( 'abbreviation', 'callout', 'highlight' ) );
$check( 'RC-04 AlloyEditor: the add menu inserts block tags', array_keys( $alloy['toolbars']['ezadd']['buttons'] ?? array() ) === array( 'callout' ) );
$check( 'RC-04 AlloyEditor: the toolbar of selected text inserts inline tags', array_keys( $alloy['toolbars']['text']['buttons'] ?? array() ) === array( 'abbreviation', 'highlight' ) );
$check( 'RC-04 AlloyEditor: after the buttons of the editor, in order', ( $alloy['toolbars']['ezadd']['buttons']['callout']['priority'] ?? 0 ) < 0
                                                                       && ( $alloy['toolbars']['text']['buttons']['abbreviation']['priority'] ?? 0 ) > ( $alloy['toolbars']['text']['buttons']['highlight']['priority'] ?? 0 ) );
$alloy = ( new RichTextConfigBuilder( $library, '@ezdesign', 'alloyeditor', array() ) )->editorSettings( array() );
$check( 'RC-04 AlloyEditor: no tag offered, no button', $alloy === array( 'custom_tags' => array(), 'toolbars' => array() ) );
$alloy25 = ( new RichTextConfigBuilder( $library, '@ezdesign', 'alloyeditor-admin-ui', array() ) )->editorSettings( array( 'callout' ) );
$check( 'RC-04 AlloyEditor 2.5: only the custom_tags list (no siteaccess toolbars)', $alloy25 === array( 'custom_tags' => array( 'callout' ) ) );

preg_match_all( '/<symbol id="([^"]+)" viewBox="[0-9. ]+"[^>]*>(?=<)/', (string)file_get_contents( $root . '/src/Resources/public/icons/custom-tags.svg' ), $matches );
$symbols = array_fill_keys( $matches[1], true );
$without = array();
foreach ( $library->definitions() as $id => $definition )
{
    if ( !isset( $symbols[(string)$definition->get( 'icon', '' )] ) )
    {
        $without[] = $id . ' (' . $definition->get( 'icon', '' ) . ')';
    }
}
$check( 'RC-05 the icon file holds the symbol every library tag names (exponential:custom-tags:sync is current)', !$without,
        count( $without ) . ' without a symbol: ' . implode( ', ', array_slice( $without, 0, 5 ) ) );
$without = array();
foreach ( $customTags as $id => $entry )
{
    list( $file, $symbol ) = explode( '#', $entry['icon'], 2 );
    if ( $file !== RichTextConfigBuilder::ICON_SPRITE || !isset( $symbols[$symbol] ) )
    {
        $without[] = $id . ' (' . $symbol . ')';
    }
}
$check( 'RC-05 every configured icon is in the icon file', !$without, implode( ', ', array_slice( $without, 0, 5 ) ) );
$own = ( new RichTextConfigBuilder( new Library( array(
    new Definition( 'known', array( 'family' => 'media', 'icon' => 'megaphone' ) ),
    new Definition( 'unknown', array( 'family' => 'media', 'icon' => 'no-such-icon' ) ),
    new Definition( 'plain', array( 'family' => 'data' ) ),
    new Definition( 'own_family', array( 'family' => 'house' ) ),
) ), '@ibexadesign', 'ckeditor5', array() ) )->customTags();
$icons = array();
foreach ( $own as $id => $entry )
{
    $icons[$id] = substr( $entry['icon'], strlen( RichTextConfigBuilder::ICON_SPRITE ) + 1 );
}
$check( 'RC-05 a tag without a symbol of its own gets the icon of its family, else the general one',
        $icons === array( 'known' => 'megaphone', 'own_family' => 'family-general', 'plain' => 'family-data', 'unknown' => 'family-media' ), json_encode( $icons ) );

// --- Container: the prepend writes the rich text configuration -----------------------------------------------
$container = new ContainerBuilder();
$container->setParameter( 'kernel.project_dir', $root );
$extension = new ExponentialPlatformCustomTagsExtension();
$container->registerExtension( $extension );
$container->loadFromExtension( 'exponential_platform_custom_tags', array( 'disabled' => array( 'video_player' ), 'scopes' => array( 'admin_group', 'site_group' ) ) );
$extension->prepend( $container );
$richtext = $container->getExtensionConfig( Generation::RICHTEXT_CONFIG_ROOT );
$siteaccess = $container->getExtensionConfig( Generation::SITEACCESS_CONFIG_ROOT );
$check( 'DI-01 custom_tags prepended under ' . Generation::RICHTEXT_CONFIG_ROOT, isset( $richtext[0]['custom_tags']['video_player'] ), json_encode( array_keys( $richtext ) ) );
$editor = isset( $siteaccess[0]['system']['admin_group']['fieldtypes'][Generation::SITEACCESS_FIELDTYPE_KEY] ) ? $siteaccess[0]['system']['admin_group']['fieldtypes'][Generation::SITEACCESS_FIELDTYPE_KEY] : array();
$check( 'DI-02 offered tags per scope; disabled tags still render', isset( $editor['custom_tags'] ) && !in_array( 'video_player', $editor['custom_tags'], true )
                                                                && in_array( 'callout', $editor['custom_tags'], true )
                                                                && isset( $siteaccess[0]['system']['site_group'] ) );
$extension->load( $container->getExtensionConfig( 'exponential_platform_custom_tags' ), $container );
$check( 'DI-03 services load', $container->hasDefinition( 'Exponential\\Platform\\CustomTags\\Bridge\\RichTextValidator' )
                               && $container->getDefinition( 'Exponential\\Platform\\CustomTags\\Bridge\\RichTextValidator' )->hasTag( Generation::VALIDATOR_TAG ) );

$twigService = $container->getDefinition( 'Exponential\\Platform\\CustomTags\\Twig\\CustomTagsExtension' );
$calls = array();
foreach ( $twigService->getMethodCalls() as $call )
{
    $calls[] = $call[0];
}
$check( 'DI-04 the label table loader, the media resolver and the stylesheet switch are wired',
        $container->getDefinition( 'Exponential\\Platform\\CustomTags\\Translation\\LabelTableLoader' )->getTag( 'translation.loader' ) === array( array( 'alias' => 'exptable' ) )
        && $calls === array( 'setStylesheets', 'setMediaResolver' ) && $container->getParameter( 'exponential_platform_custom_tags.stylesheets' ) === true );
$container->register( 'ibexa.api.service.location', 'stdClass' );
( new \Exponential\Platform\CustomTags\DependencyInjection\Compiler\MediaServicesPass() )->process( $container );
$mediaArguments = $container->getDefinition( 'Exponential\\Platform\\CustomTags\\Media\\MediaResolver' )->getArguments();
$check( 'DI-05 the media resolver gets the repository services the generation has, null for the others',
        (string)$mediaArguments[0] === 'ibexa.api.service.location' && $mediaArguments[1] === null && $mediaArguments[2] === null );

// --- Document validation -------------------------------------------------------------------------------------
$docbook = function ( $body )
{
    $document = new DOMDocument();
    $document->loadXML( '<?xml version="1.0" encoding="UTF-8"?>' . "\n" . '<section xmlns="http://docbook.org/ns/docbook" xmlns:ezxhtml="http://ibexa.co/xmlns/dxp/docbook/xhtml" version="5.0-variant ezpublish-1.0">' . $body . '</section>' );
    return $document;
};
$validator = new DocumentValidator( $library );
$ok = $docbook( '<eztemplate name="callout"><ezcontent><para>x</para></ezcontent><ezconfig><ezvalue key="variant">tip</ezvalue></ezconfig></eztemplate>' );
$check( 'DV-01 a valid tag passes', $validator->validateDocument( $ok ) === array() );
$bad = $docbook( "\n" . '<eztemplate name="callout"><ezcontent><para>x</para></ezcontent><ezconfig><ezvalue key="variant">loud</ezvalue></ezconfig></eztemplate>' );
$errors = $validator->validateDocument( $bad );
$check( 'DV-02 a wrong value fails with the tag and the line', count( $errors ) === 1 && strpos( $errors[0], "custom tag 'callout' (line 3)" ) === 0, implode( ' | ', $errors ) );
$scheme = $docbook( '<eztemplate name="video_player"><ezcontent/><ezconfig><ezvalue key="url">javascript:alert(1)</ezvalue><ezvalue key="title">t</ezvalue></ezconfig></eztemplate>' );
$check( 'DV-03 URL scheme refused', count( $validator->validateDocument( $scheme ) ) === 1 );
$missing = $docbook( '<eztemplate name="video_player"><ezcontent/><ezconfig><ezvalue key="title">t</ezvalue></ezconfig></eztemplate>' );
$check( 'DV-04 a missing required attribute fails', count( $validator->validateDocument( $missing ) ) === 1 );
$alias = $docbook( '<eztemplate name="Ausklappbarer_Textabschnitt"><ezcontent><para>x</para></ezcontent><ezconfig><ezvalue key="Name">Mehr</ezvalue></ezconfig></eztemplate>' );
$check( 'DV-05 alias with an attribute alias passes', $validator->validateDocument( $alias ) === array(), implode( ' | ', $validator->validateDocument( $alias ) ) );
$unknown = $docbook( '<eztemplate name="someone_elses_tag"><ezconfig><ezvalue key="x">y</ezvalue></ezconfig></eztemplate><eztemplate name="callout"><ezcontent/><ezconfig><ezvalue key="legacy_extra">kept</ezvalue></ezconfig></eztemplate>' );
$check( 'DV-06 tags outside the library and undeclared attributes are left alone', $validator->validateDocument( $unknown ) === array() );
$nested = new DocumentValidator( new Library( array( new Definition( 'outer', array( 'contains' => 'inline' ) ), new Definition( 'inner', array() ) ) ) );
$nestedDoc = $docbook( '<eztemplate name="outer"><ezcontent><eztemplate name="inner"><ezcontent/></eztemplate><para><eztemplateinline name="inner"><ezcontent/></eztemplateinline></para></ezcontent></eztemplate>' );
$nestedErrors = $nested->validateDocument( $nestedDoc );
$check( 'DV-07 nesting: a block child of an inline-only tag fails, the inline child passes', count( $nestedErrors ) === 1 && strpos( $nestedErrors[0], "may not contain custom tag 'inner'" ) !== false, implode( ' | ', $nestedErrors ) );
$style = $docbook( '<eztemplate name="callout" type="style"><ezcontent/></eztemplate>' );
$check( 'DV-08 custom styles are not checked', $validator->validateDocument( $style ) === array() );

// --- Parity, drafts, translations ----------------------------------------------------------------------------
$catalogue = XliffCatalogue::fromDirectory( Generation::TRANSLATION_PREFIX, $root . '/src/Resources/translations' );
$exceptions = Exceptions::fromFile( $root . '/src/Resources/config/parity-exceptions.yaml' );
$results = ( new ParityChecker( $manifest, $library, $exceptions, $catalogue ) )->check();
$summary = array();
foreach ( $results as $result )
{
    $summary[] = $result['status'] . ' ' . $result['tag'] . ': ' . $result['message'];
}
$check( 'PY-01 the library matches the kernel manifest, labels in every language', ParityChecker::passed( $results ), implode( ' | ', $summary ) );
$tableLocales = LabelTableLoader::locales( $root . '/src/Resources/translations' );
$check( 'PY-01 English keyed, the other languages as tables (the languages Platform converts to)', $catalogue->locales() === array( 'en' )
        && count( $tableLocales ) >= 38 && in_array( 'de', $tableLocales, true ) && in_array( 'pt_BR', $tableLocales, true )
        && $tableLocales === LabelTableLoader::locales( $root . '/src/Resources/translations', 'custom_tags_texts' )
        && array_keys( \Symfony\Component\Yaml\Yaml::parseFile( $root . '/src/Resources/config/translation-locales.yaml' )['locales'] ) === $tableLocales, implode( ',', $tableLocales ) );
$tags = $manifest->tags();
$drift = $tags;
$drift['callout']['attributes']['variant']['options'][] = 'loud';
$driftData = array( 'schema' => Manifest::SCHEMA, 'tags' => $drift );
$scriptDrift = $tags;
$scriptDrift['callout']['javascript'] = array( 'customtags/new-behavior.js' );
$check( 'PY-04 a kernel script the Platform tag does not link, or the bundle does not ship, is reported',
        !ParityChecker::passed( ( new ParityChecker( new Manifest( array( 'schema' => Manifest::SCHEMA, 'tags' => $scriptDrift ) ), $library ) )->check() )
        && !ParityChecker::passed( ( new ParityChecker( $manifest, $library, $exceptions, null, $root . '/tests/fixtures' ) )->check() )
        && ParityChecker::passed( ( new ParityChecker( $manifest, $library, $exceptions, null, $root . '/src/Resources/public' ) )->check() ) );
$check( 'PY-02 drift is reported', !ParityChecker::passed( ( new ParityChecker( new Manifest( $driftData ), $library ) )->check() ) );
$trusted = $tags;
$trusted['callout']['trusted'] = true;
$check( 'PY-03 a trusted kernel tag fails unless it is an exception', !ParityChecker::passed( ( new ParityChecker( new Manifest( array( 'schema' => Manifest::SCHEMA, 'tags' => $trusted ) ), $library ) )->check() )
                                                                    && ParityChecker::passed( ( new ParityChecker( new Manifest( array( 'schema' => Manifest::SCHEMA, 'tags' => $trusted ) ), $library, array( 'callout' => 'raw HTML' ) ) )->check() ) );
$check( 'PY-04 not a manifest is refused', $throws( function () { new Manifest( array( 'tags' => array() ) ); } ) !== null );
$scripts = array_map( 'basename', glob( $root . '/src/Resources/public/js/*.js' ) );
$stylesheets = array_values( array_diff( array_map( 'basename', glob( $root . '/src/Resources/public/css/*.css' ) ), array( 'customtags.css' ) ) );
$generator = new DraftGenerator( $manifest, new Library( array() ), array(), Generation::TRANSLATION_PREFIX, $scripts, array(), $stylesheets );
$files = $generator->files();
$check( 'DR-01 drafts for every kernel tag the library lacks', count( $generator->pending() ) === count( $tags ) && isset( $files['config/library/layout.yaml'], $files['translations/custom_tags.en.xliff'] ) );
$drafted = array();
foreach ( $files as $path => $contents )
{
    if ( strpos( $path, 'config/library/' ) === 0 )
    {
        $data = Yaml::parse( $contents );
        $drafted += $data['tags'];
    }
}
$shipped = array();
foreach ( LibraryLoader::files( array( $libraryDir ) ) as $file )
{
    $data = Yaml::parse( file_get_contents( $file ) );
    $shipped += $data['tags'];
}
ksort( $drafted );
ksort( $shipped );
$check( 'DR-02 the shipped library equals what the generator drafts from the kernel manifest', $drafted == $shipped );
$check( 'DR-03 nothing pending against the shipped library', ( new DraftGenerator( $manifest, $library, $exceptions, Generation::TRANSLATION_PREFIX, $scripts, array(), $stylesheets ) )->files() === array() );
$xliff = XliffCatalogue::write( 'de', array( 'b' => 'Zwei & <drei>', 'a' => 'Eins' ) );
$tmp = sys_get_temp_dir() . '/exp-ct-' . getmypid() . '.xliff';
file_put_contents( $tmp, $xliff );
$read = XliffCatalogue::read( $tmp );
unlink( $tmp );
$check( 'TR-01 XLIFF round trip, sorted, escaped', $read === array( 'a' => 'Eins', 'b' => 'Zwei & <drei>' ) && strpos( $xliff, 'resname="a"' ) < strpos( $xliff, 'resname="b"' ) );
$check( 'TR-02 DOCTYPE refused', $throws( function () { $f = sys_get_temp_dir() . '/exp-ct-dtd-' . getmypid() . '.xliff'; file_put_contents( $f, '<?xml version="1.0"?><!DOCTYPE x [<!ENTITY e SYSTEM "file:///etc/passwd">]><x>&e;</x>' ); try { XliffCatalogue::read( $f ); } finally { unlink( $f ); } } ) !== null );

// --- Video facade --------------------------------------------------------------------------------------------
$yt = VideoFacade::video( 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', 30 );
$check( 'VF-01 YouTube through youtube-nocookie, start kept', $yt && $yt['frame'] === 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?autoplay=1&start=30' && $yt['link'] === 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30s' );
$vimeo = VideoFacade::video( 'https://vimeo.com/76979871' );
$check( 'VF-02 Vimeo with dnt', $vimeo && $vimeo['frame'] === 'https://player.vimeo.com/video/76979871?autoplay=1&dnt=1' );
$check( 'VF-03 anything else is no video', VideoFacade::video( 'https://evil.example/watch?v=dQw4w9WgXcQ' ) === null && VideoFacade::video( 'javascript:alert(1)' ) === null );
foreach ( array( VideoFacade::video( 'https://youtu.be/dQw4w9WgXcQ' ), $yt, $vimeo ) as $video )
{
    $check( 'VF-04 frame host is one of the allowed hosts', in_array( parse_url( $video['frame'], PHP_URL_HOST ), VideoFacade::FRAME_HOSTS, true ) );
}

// --- Templates -----------------------------------------------------------------------------------------------
$loader = new \Twig\Loader\FilesystemLoader();
$loader->addPath( $root . '/src/Resources/views/themes/standard', trim( Generation::DESIGN_NAMESPACE, '@' ) );
$twig = new \Twig\Environment( $loader, array( 'strict_variables' => true, 'autoescape' => 'html' ) );
$twig->addExtension( new CustomTagsExtension( $library, true ) );
$twig->addFilter( new \Twig\TwigFilter( 'trans', function ( $id, array $parameters = array(), $domain = null ) { return strtr( $id, $parameters ); } ) );
$render = function ( $name, array $params, $content = '<p>Inner</p>' ) use ( $twig, $customTags )
{
    return $twig->render( $customTags[$name]['template'], array( 'name' => $name, 'params' => $params, 'content' => $content, 'align' => null ) );
};
$hostile = '"><script>alert(1)</script>';
$html = $render( 'callout', array( 'variant' => 'tip', 'title' => $hostile ) );
$check( 'TP-01 callout: root markup, kind class, heading linked', strpos( $html, '<aside class="exp-tag exp-tag-callout exp-tag-callout--tip" data-exp-tag="callout" role="note" aria-labelledby="exp-tag-callout-' ) === 0, $html );
$check( 'TP-02 values escaped, inner content raw', strpos( $html, '<script>alert(1)</script>' ) === false && strpos( $html, '&lt;script&gt;' ) !== false && strpos( $html, '<p>Inner</p>' ) !== false );
$check( 'TP-03 assets once per page', substr_count( $html . $render( 'callout', array() ), 'customtags.css' ) === 1 );
$check( 'TP-04 an unknown kind falls back to info', strpos( $render( 'callout', array( 'variant' => 'x" onclick="y' ) ), 'exp-tag-callout--info' ) !== false );
$details = $render( 'Ausklappbarer_Textabschnitt', array( 'Name' => 'Mehr lesen', 'open' => 'true' ) );
$check( 'TP-05 alias + attribute alias render with the tag template', strpos( $details, '<details class="exp-tag exp-tag-collapsible" data-exp-tag="collapsible_section" open>' ) === 0 && strpos( $details, 'Mehr lesen' ) !== false, $details );
$closed = $render( 'collapsible_section', array( 'title' => 'T' ) );
$check( 'TP-05 closed by default', strpos( $closed, ' open>' ) === false );
$video = $render( 'video_player', array( 'url' => 'https://youtu.be/dQw4w9WgXcQ', 'title' => $hostile ), '' );
$check( 'TP-06 video: no frame on load, facade link works without JavaScript', strpos( $video, '<iframe' ) === false && strpos( $video, 'href="https://www.youtube.com/watch?v=dQw4w9WgXcQ"' ) !== false && strpos( $video, 'exp-consent-facade.js' ) !== false, $video );
$check( 'TP-06 video: JSON-LD cannot break out of the script element', strpos( $video, '</script>alert' ) === false && preg_match( '#<script type="application/ld\+json">[^<]*</script>#', $video ) === 1 );
$check( 'TP-07 video: an unknown address shows the unavailable notice', strpos( $render( 'video_player', array( 'url' => 'https://evil.example/', 'title' => 't' ), '' ), 'exp-tag-consent__unavailable' ) !== false );
foreach ( array_keys( $library->definitions() ) as $id )
{
    $check( "TP-08 every library tag has a template: $id", is_file( $root . '/src/Resources/views/themes/standard/custom_tags/' . $id . '.html.twig' ) );
}

// --- Generated templates: every tag with hostile values ------------------------------------------------------
$hostileUrl = 'javascript:alert(1)';
$broken = array();
$leaks = array();
foreach ( $library->definitions() as $id => $definition )
{
    $values = array();
    foreach ( $definition->attributes() as $attributeName => $attribute )
    {
        switch ( $attribute->type() )
        {
            case 'url':
                $values[$attributeName] = $hostileUrl;
                break;
            case 'select':
            case 'color':
                $values[$attributeName] = 'x" onmouseover="alert(1)';
                break;
            case 'boolean':
                $values[$attributeName] = 'true';
                break;
            default:
                $values[$attributeName] = $hostile;
        }
    }
    try
    {
        $out = $render( $id, $values, '<p>Inner</p>' );
    }
    catch ( \Throwable $e )
    {
        $broken[] = "$id: " . $e->getMessage();
        continue;
    }
    if ( strpos( $out, '<script>alert' ) !== false || stripos( $out, 'href="javascript:' ) !== false || strpos( $out, '" onmouseover="' ) !== false
         || stripos( $out, '<iframe' ) !== false || preg_match( '#\ssrc="(?:https?:)?//#i', $out ) )
    {
        $leaks[] = $id;
    }
}
$check( 'TP-09 every library template renders with hostile values (strict variables)', !$broken, implode( ' | ', array_slice( $broken, 0, 5 ) ) );
$check( 'TP-10 no template writes a hostile value, a javascript: link, a frame or an external source', !$leaks, implode( ', ', array_slice( $leaks, 0, 20 ) ) );
$acast = $render( 'acast_episode', array( 'url' => 'https://shows.acast.com/show-1/episodes/episode-2', 'title' => $hostile ), '' );
$check( 'TP-11 embed tag: facade with the provider frame as data, link to the provider page, no frame loaded',
        strpos( $acast, 'data-exp-consent-frame="https://embed.acast.com/show-1/episode-2"' ) !== false
        && strpos( $acast, 'href="https://shows.acast.com/show-1/episodes/episode-2"' ) !== false && stripos( $acast, '<iframe' ) === false, $acast );
$check( 'TP-11 embed tag: an address of another site shows the unavailable notice',
        strpos( $render( 'acast_episode', array( 'url' => 'https://evil.example/show/episodes/x', 'title' => 't' ), '' ), 'exp-tag-consent__unavailable' ) !== false );

// --- Consent facade ------------------------------------------------------------------------------------------
$consent = ConsentFacade::fromFile( $root . '/src/Resources/config/consent-providers.yaml' );
$check( 'CF-01 the provider table and the frame hosts are shipped', count( $consent->providers() ) > 100 && count( $consent->frameHosts() ) > 100 );
$hostless = array();
foreach ( $consent->providers() as $providerId => $provider )
{
    foreach ( $provider['patterns'] as $pattern )
    {
        $host = parse_url( str_replace( array( '{', '}' ), array( 'x', 'x' ), $pattern[1] ), PHP_URL_HOST );
        if ( strpos( $pattern[1], '{h}' ) === false && !preg_match( '#^https://\[#', $pattern[1] ) && preg_match( '#^https://[a-z0-9.-]+/#', $pattern[1] ) && !in_array( $host, $consent->frameHosts(), true ) )
        {
            $hostless[] = "$providerId ($host)";
        }
    }
}
$check( 'CF-02 every fixed frame host of the provider table is an allowed host', !$hostless, implode( ', ', $hostless ) );
$check( 'CF-03 embed: unknown provider, other site or markup in the address give no facade',
        $consent->facade( 'embed', array( 'provider' => 'nope', 'url' => 'https://shows.acast.com/a/episodes/b' ) ) === null
        && $consent->facade( 'embed', array( 'provider' => 'acast', 'url' => 'https://evil.example/a/episodes/b' ) ) === null
        && $consent->facade( 'embed', array( 'provider' => 'acast', 'url' => 'https://shows.acast.com/a/episodes/b"><x' ) ) === null );
$check( 'CF-04 frame: only an https address on an allowed host',
        $consent->facade( 'frame', array( 'url' => 'https://evil.example/' ) ) === null
        && $consent->facade( 'frame', array( 'url' => 'http://www.openstreetmap.org/' ) ) === null
        && ( new ConsentFacade( array(), array( 'intranet.example' ) ) )->facade( 'frame', array( 'url' => 'https://intranet.example/x' ) ) !== null );
$map = $consent->facade( 'map', array( 'latitude' => '52.52', 'longitude' => '13.405', 'zoom' => '12' ) );
$check( 'CF-05 map, route, street view and weather build an allowed frame', $map && $map['provider'] === 'openstreetmap'
        && $consent->facade( 'route', array( 'from' => 'Berlin', 'to' => 'Hamburg', 'mode' => 'cycling' ) ) !== null
        && $consent->facade( 'street_view', array( 'latitude' => '48.8584', 'longitude' => '2.2945' ) ) !== null
        && $consent->facade( 'weather', array( 'latitude' => '47.0', 'longitude' => '8.0' ) ) !== null
        && $consent->facade( 'map', array( 'latitude' => '91', 'longitude' => '0' ) ) === null );
$check( 'CF-06 an unknown kind gives no facade', $consent->facade( 'nope', array( 'url' => 'https://www.youtube.com/watch?v=dQw4w9WgXcQ' ) ) === null );

// --- Nesting and addresses -----------------------------------------------------------------------------------
$textOnly = new Definition( 'x', array( 'contains' => 'text' ) );
$check( 'CT-01 contains text takes no child tag', !$textOnly->mayContain( 'callout', false ) && !$textOnly->mayContain( 'abbreviation', true ) );
$extension = new CustomTagsExtension( $library, true );
$check( 'UR-01 exp_custom_tag_url keeps http, https, mailto, tel and site paths',
        $extension->url( 'https://example.com/a?b=c' ) === 'https://example.com/a?b=c' && $extension->url( 'mailto:a@example.com' ) === 'mailto:a@example.com'
        && $extension->url( 'tel:+49301234' ) === 'tel:+49301234' && $extension->url( '/path' ) === '/path' );
$check( 'UR-02 exp_custom_tag_url refuses javascript:, data:, protocol-relative and markup',
        $extension->url( 'javascript:alert(1)' ) === '' && $extension->url( 'data:text/html,x' ) === '' && $extension->url( '//evil.example/' ) === ''
        && $extension->url( 'https://example.com/"><x' ) === '' && $extension->url( ' JaVaScRiPt:alert(1)' ) === '' );
$check( 'UR-03 a location link without a router gives no address', $extension->url( 'ezlocation://42' ) === '' );
$check( 'LB-01 option labels: the kernel\'s English label, else the value in words',
        ( new Attribute( 'v', array( 'type' => 'select', 'options' => array( 'info', 'big_one' ), 'option_labels' => array( 'info' => 'Information' ) ) ) )->optionLabel( 'info' ) === 'Information'
        && ( new Attribute( 'v', array( 'type' => 'select', 'options' => array( 'big_one' ) ) ) )->optionLabel( 'big_one' ) === 'Big one' );

// --- Tags ported from the kernel: markup contract, assets, texts ----------------------------------------------
require_once __DIR__ . '/MarkupSignature.php';
$fixtureMedia = new class
{
    public function fetch( $kind, array $parameters )
    {
        $id = isset( $parameters['node_id'] ) ? $parameters['node_id'] : ( isset( $parameters['parent_node_id'] ) ? $parameters['parent_node_id'] : 0 );
        if ( !is_numeric( $id ) || (int)$id <= 0 )
        {
            return null;
        }
        switch ( $kind )
        {
            case 'image': return MarkupSignature::IMAGE;
            case 'images': return array_fill( 0, 3, MarkupSignature::IMAGE );
            case 'file': return MarkupSignature::FILE;
            case 'files': return array_fill( 0, 3, MarkupSignature::FILE );
        }
        return null;
    }
};
$portedExtension = new CustomTagsExtension( $library, true );
$portedExtension->setMediaResolver( $fixtureMedia );
$portedTwig = new \Twig\Environment( $loader, array( 'strict_variables' => true, 'autoescape' => 'html' ) );
$portedTwig->addExtension( $portedExtension );
$renderPorted = function ( $name, array $params, $content ) use ( $portedTwig, $customTags )
{
    return $portedTwig->render( $customTags[$name]['template'], array( 'name' => $name, 'params' => $params, 'content' => $content, 'align' => null ) );
};
$markup = json_decode( (string)file_get_contents( __DIR__ . '/fixtures/kernel-markup.json' ), true );
$different = array();
$unsafe = array();
$doubleEscaped = array();
foreach ( $markup['tags'] as $id => $expected )
{
    $definition = $library->resolve( $id );
    $html = $renderPorted( $id, MarkupSignature::sampleValues( $definition ), MarkupSignature::sampleContent( $definition ) );
    $actual = MarkupSignature::of( $html, $id );
    if ( $actual !== $expected )
    {
        $i = 0;
        while ( $actual && $i < count( $actual ) && $i < count( $expected ) && $actual[$i] === $expected[$i] )
        {
            $i++;
        }
        $different[] = "$id: kernel " . ( isset( $expected[$i] ) ? $expected[$i] : '-' ) . ' bundle ' . ( isset( $actual[$i] ) ? $actual[$i] : '-' );
    }
    if ( preg_match( '#<script(?![^>]*\b(?:src="/bundles/|type="application/ld\+json"))|\sstyle=|\son[a-z]+=#i', $html ) )
    {
        $unsafe[] = $id;
    }
    if ( preg_match( '/&amp;(?:amp|lt|gt|quot|#[0-9]+|[a-z]+);/', $html ) )
    {
        $doubleEscaped[] = $id;
    }
}
$check( 'MK-01 every tag ported from the kernel has the kernel\'s markup (elements, classes, data and aria attributes, ids) ('
        . count( $markup['tags'] ) . ' tags)', count( $markup['tags'] ) >= 160 && !$different, implode( ' | ', array_slice( $different, 0, 3 ) ) );
$check( 'MK-02 no inline script, style or event handler in a ported tag (strict CSP)', !$unsafe, implode( ', ', $unsafe ) );
$check( 'MK-15 no ported tag escapes an entity twice (the kernel prints its built strings unescaped)', !$doubleEscaped, implode( ', ', $doubleEscaped ) );
$notPorted = array();
foreach ( array_keys( $markup['tags'] ) as $id )
{
    foreach ( (array)$library->resolve( $id )->get( 'allowed_children', array() ) as $child )
    {
        if ( !isset( $markup['tags'][$child] ) && !in_array( $child, array( 'data_table', 'defined_term' ), true ) )
        {
            $notPorted[] = "$id: $child";
        }
    }
}
$tabsHtml = $renderPorted( 'tabs', array( 'label' => 'Tabs' ), $renderPorted( 'tab_panel', array( 'title' => 'One' ), '<p>1</p>' ) );
$check( 'MK-16 every item tag of a ported container is ported too, so its script finds the markup it reads (tab titles)',
        !$notPorted && strpos( $tabsHtml, 'class="exp-tag-tab-panel__title"' ) !== false, implode( ', ', $notPorted ) );
$fileHtml = $renderPorted( 'file_attachment', array( 'file' => '9', 'label' => 'Brochure' ), '' );
$check( 'MK-17 file_attachment: a download link to the file with its type and size, as in the kernel',
        strpos( $fileHtml, '<a class="exp-tag-file__link" href="' . MarkupSignature::FILE['url'] . '" download="' . MarkupSignature::FILE['filename'] . '">Brochure</a>' ) !== false
        && strpos( $fileHtml, '(MP4, 1.00 MB)' ) !== false, $fileHtml );
$check( 'MK-18 exp_custom_tag_size writes sizes as the kernel\'s si( byte, auto ): bytes below a kilobyte, else two decimals',
        $portedExtension->size( 0 ) === '0 B' && $portedExtension->size( 512 ) === '512 B' && $portedExtension->size( 1536 ) === '1.50 kB'
        && $portedExtension->size( 1048576 ) === '1.00 MB' && $portedExtension->size( 'x' ) === '0 B',
        $portedExtension->size( 1536 ) . ' / ' . $portedExtension->size( 1048576 ) );
$wbr = $render( 'word_break', array( 'hyphen' => 'false' ), '' );
$shy = $render( 'word_break', array( 'hyphen' => 'true' ), '' );
$check( 'MK-03 word_break: a break opportunity (<wbr>), with a hyphen a soft hyphen', strpos( $wbr, '<wbr />' ) !== false && strpos( $shy, '&shy;' ) !== false && strpos( $shy, '<wbr' ) === false, $wbr . $shy );
$missingAssets = array();
foreach ( $library->definitions() as $id => $definition )
{
    foreach ( $definition->get( 'javascript', array() ) as $script )
    {
        $file = $root . '/src/Resources/public/js/' . $script;
        if ( !is_file( $file ) || strpos( (string)file_get_contents( $file, false, null, 0, 1200 ), 'License: GNU General Public License v2.0' ) === false )
        {
            $missingAssets[] = "$id: $script";
        }
    }
    foreach ( $definition->get( 'stylesheets', array() ) as $stylesheet )
    {
        if ( !is_file( $root . '/src/Resources/public/css/' . $stylesheet ) )
        {
            $missingAssets[] = "$id: $stylesheet";
        }
    }
}
$check( 'MK-04 every script and stylesheet a tag links is shipped, the scripts with their license header', !$missingAssets, implode( ', ', array_slice( $missingAssets, 0, 10 ) ) );
$quiet = new CustomTagsExtension( $library, true );
$quiet->setStylesheets( false );
$assets = $quiet->assets( 'tabs' );
$loud = ( new CustomTagsExtension( $library, true ) )->assets( 'tabs' );
$check( 'MK-05 stylesheets: false links the scripts only; by default the shared and the family stylesheet once',
        strpos( $assets, '.css' ) === false && strpos( $assets, 'js/tabs.js' ) !== false
        && strpos( $loud, 'css/customtags.css' ) !== false && strpos( $loud, 'css/layout.css' ) !== false && strpos( $loud, 'js/tabs.js' ) !== false, $assets . ' / ' . $loud );
$texts = XliffCatalogue::read( $root . '/src/Resources/translations/custom_tags_texts.en.xliff' );
$untranslatable = array();
foreach ( glob( $root . '/src/Resources/views/themes/standard/custom_tags/*.html.twig' ) as $file )
{
    preg_match_all( "/exp_custom_tag_text\(\s*'((?:[^'\\\\]|\\\\.)*)'/", (string)file_get_contents( $file ), $found );
    foreach ( $found[1] as $text )
    {
        if ( !isset( $texts[stripcslashes( $text )] ) )
        {
            $untranslatable[] = basename( $file ) . ': ' . $text;
        }
    }
}
$check( 'MK-06 every template text is in the text catalogue (exponential:custom-tags:sync is current)', !$untranslatable && count( $texts ) > 100, implode( ', ', array_slice( $untranslatable, 0, 5 ) ) );
$germanTexts = LabelTableLoader::read( $root . '/src/Resources/translations/custom_tags_texts.de.exptable' );
$check( 'MK-07 the German text table translates every template text', !array_diff_key( $texts, $germanTexts ) && $germanTexts['Previous'] !== 'Previous' );
$tableLoader = new LabelTableLoader( $library, Generation::TRANSLATION_PREFIX );
$germanCatalogue = $tableLoader->load( $root . '/src/Resources/translations/custom_tags.de.exptable', 'de', 'custom_tags' );
$germanLabels = $germanCatalogue->all( 'custom_tags' );
$englishLabels = XliffCatalogue::read( $root . '/src/Resources/translations/custom_tags.en.xliff' );
$check( 'TB-01 a label table gives the library keys of every English label it translates',
        count( $germanLabels ) > 7000 && !array_diff_key( $germanLabels, $englishLabels ) && $germanLabels[Generation::TRANSLATION_PREFIX . '.tabs.label'] !== 'Tabs', count( $germanLabels ) );
$translator = new \Symfony\Component\Translation\Translator( 'de' );
$translator->addLoader( 'array', new \Symfony\Component\Translation\Loader\ArrayLoader() );
$translator->addLoader( LabelTableLoader::FORMAT, $tableLoader );
$translator->addResource( 'array', $englishLabels, 'en', 'custom_tags' );
$translator->addResource( LabelTableLoader::FORMAT, $root . '/src/Resources/translations/custom_tags.de.exptable', 'de', 'custom_tags' );
$translator->addResource( LabelTableLoader::FORMAT, $root . '/src/Resources/translations/custom_tags_texts.de.exptable', 'de', 'custom_tags_texts' );
$translator->setFallbackLocales( array( 'en' ) );
$untranslated = array_diff_key( $englishLabels, $germanLabels );
$fallbackKey = key( $untranslated );
$check( 'TB-02 through the Symfony translator: German from the table, English for what it lacks, template texts with placeholders',
        $translator->trans( Generation::TRANSLATION_PREFIX . '.tabs.label', array(), 'custom_tags', 'de_DE' ) === $germanLabels[Generation::TRANSLATION_PREFIX . '.tabs.label']
        && $translator->trans( $fallbackKey, array(), 'custom_tags', 'de' ) === $englishLabels[$fallbackKey]
        && $translator->trans( 'Previous', array(), 'custom_tags_texts', 'de' ) === $germanTexts['Previous'] );
$germanTwig = new CustomTagsExtension( $library, true, $translator, Generation::TRANSLATION_PREFIX );
$check( 'TB-03 exp_custom_tag_text translates, English when there is no translator', $germanTwig->text( 'Previous' ) === $germanTexts['Previous']
        && ( new CustomTagsExtension( $library, true ) )->text( '%n of %count', array( '%n' => 2, '%count' => 5 ) ) === '2 of 5' );
$tag = $portedExtension->tag( 'countdown_offer', array( 'price' => '9.5', 'deadline' => '2026-12-31', 'url' => 'javascript:alert(1)', 'title' => '<b>x</b>' ) );
$check( 'MK-08 exp_custom_tag: typed values, printable strings, unsafe addresses empty',
        $tag['value']['price'] === 9.5 && $tag['value']['deadline']['iso'] === '2026-12-31' && $tag['attr']['deadline'] === '2026-12-31'
        && $tag['attr']['url'] === '' && $tag['attr']['title'] === '<b>x</b>' && strpos( $tag['id'], 'exp-tag-countdown_offer-' ) === 0, json_encode( $tag ) );
$labels = $portedExtension->mediaLabels();
$check( 'MK-09 media labels: escaped data attributes for the media scripts', strpos( $labels, ' data-exp-l-prev="Previous"' ) === 0 && substr_count( $labels, 'data-exp-l-' ) === 15 );
$quote = $renderPorted( 'pull_quote', array( 'author' => 'A </script><b>' ), '<p>Words &amp; more</p>' );
$check( 'MK-10 JSON-LD: data only, cannot leave its element', preg_match( '#<script type="application/ld\+json">([^<]*)</script>#', $quote, $ld ) === 1
        && json_decode( $ld[1], true )['creator'] === 'A' && json_decode( $ld[1], true )['text'] === 'Words & more', $quote );
$table = $render( 'data_table', array( 'data' => 'North=1,2;South=3', 'series' => 'Q1,Q2', 'sortable' => 'true', 'title' => 'T' ), '' );
$check( 'MK-11 data_table: a complete table without JavaScript, sortable for data_table.js',
        strpos( $table, 'data-exp-sortable="1"' ) !== false && strpos( $table, '<th scope="col">Q2</th>' ) !== false
        && strpos( $table, '<th scope="row">South</th><td>3</td><td>0</td>' ) !== false && $library->resolve( 'data_table' )->get( 'javascript' ) === array( 'data_table.js' ), $table );
$check( 'MK-12 the media tags render their empty state without a repository', strpos( $render( 'image_compare', array( 'before' => '2', 'after' => '3' ), '' ), 'exp-tag-media__missing' ) !== false );
$asked = array();
$recordingMedia = new class( $fixtureMedia, $asked )
{
    private $inner;
    private $asked;
    public function __construct( $inner, array &$asked ) { $this->inner = $inner; $this->asked = &$asked; }
    public function fetch( $kind, array $parameters ) { $this->asked[] = array( $kind, $parameters ); return $this->inner->fetch( $kind, $parameters ); }
};
$recordingExtension = new CustomTagsExtension( $library, true );
$recordingExtension->setMediaResolver( $recordingMedia );
$recordingTwig = new \Twig\Environment( $loader, array( 'strict_variables' => true, 'autoescape' => 'html' ) );
$recordingTwig->addExtension( $recordingExtension );
$limits = array();
foreach ( array( array(), array( 'limit' => '5' ), array( 'limit' => 'many' ) ) as $limitParams )
{
    $asked = array();
    $recordingTwig->render( $customTags['slideshow_deck']['template'], array( 'name' => 'slideshow_deck', 'params' => array( 'folder' => '2' ) + $limitParams, 'content' => '', 'align' => null ) );
    $limits[] = $asked[0][0] === 'images' ? $asked[0][1]['limit'] : null;
}
$check( 'MK-13 slideshow_deck asks for as many images as its limit; a stored tag without one (or an invalid one) gets the default 100',
        $limits === array( 100, 5, 100 ), json_encode( $limits ) );
$withCaptions = $renderPorted( 'video_transcript', array( 'file' => '2', 'transcript' => '3', 'captions' => '4' ), '' );
$withoutCaptions = $renderPorted( 'video_transcript', array( 'file' => '2', 'transcript' => '3' ), '' );
$placeholders = array();
foreach ( glob( $root . '/src/Resources/views/themes/standard/custom_tags/*.html.twig' ) as $file )
{
    if ( preg_match( "/exp_custom_tag_media\('[a-z]+', \{[^}]*\): null[,}]/", (string)file_get_contents( $file ) ) )
    {
        $placeholders[] = basename( $file );
    }
}
$check( 'MK-14 video_transcript links its captions file as a track; no ported template asks for media with a setting the tag does not declare',
        strpos( $withCaptions, '<track kind="captions"' ) !== false && strpos( $withoutCaptions, '<track' ) === false && !$placeholders, implode( ', ', $placeholders ) );

// --- Media resolver: the repository's images and files, by location ------------------------------------------
$field = function ( $type, $identifier, array $value ) { return (object)array( 'fieldTypeIdentifier' => $type, 'fieldDefIdentifier' => $identifier, 'value' => (object)$value ); };
$mediaContent = new class( array( $field( 'ibexa_image', 'image', array( 'uri' => '/var/image.jpg', 'width' => 800, 'height' => 600, 'alternativeText' => 'Alt' ) ),
                                  $field( 'ibexa_binaryfile', 'file', array( 'uri' => '/var/a.pdf', 'fileName' => 'a.pdf', 'fileSize' => 10, 'mimeType' => 'application/pdf' ) ) ) )
{
    private $fields;
    public $contentInfo;
    public function __construct( $fields ) { $this->fields = $fields; $this->contentInfo = (object)array( 'id' => 7, 'name' => 'Item' ); }
    public function getFields() { return $this->fields; }
    public function getVersionInfo() { return null; }
};
$mediaLocations = new class
{
    public function loadLocation( $id ) { if ( $id === 13 ) { throw new \RuntimeException( 'unauthorized' ); } return (object)array( 'id' => $id, 'contentInfo' => (object)array( 'id' => 7 ) ); }
    public function loadLocationChildren( $location, $offset, $limit ) { return (object)array( 'locations' => array( $this->loadLocation( 5 ), $this->loadLocation( 6 ) ) ); }
};
$mediaContents = new class( $mediaContent ) { private $c; public function __construct( $c ) { $this->c = $c; } public function loadContentByContentInfo( $i ) { return $this->c; } };
$variations = new class { public function getVariation( $field, $versionInfo, $alias ) { return (object)array( 'uri' => '/var/image_' . $alias . '.jpg', 'width' => 200, 'height' => 150 ); } };
$mediaRouter = new class { public function generate( $route, array $parameters ) { if ( $route === 'ibexa.content.download' ) { return '/content/download/' . $parameters['contentId'] . '/' . $parameters['fieldIdentifier'] . '/' . $parameters['filename']; } if ( $route === 'ibexa.url.alias' ) { return '/item-' . $parameters['locationId']; } throw new \RuntimeException( 'no route' ); } };
$resolver = new MediaResolver( $mediaLocations, $mediaContents, $variations, $mediaRouter );
$image = $resolver->fetch( 'image', array( 'node_id' => '4', 'alias' => 'medium' ) );
$check( 'MR-01 image: the alias variation, the original, alt text and the location address',
        $image === array( 'url' => '/var/image_medium.jpg', 'width' => 200, 'height' => 150, 'full_url' => '/var/image.jpg', 'alt' => 'Alt', 'name' => 'Item', 'node_url' => '/item-4' ), json_encode( $image ) );
$pdf = $resolver->fetch( 'file', array( 'node_id' => 4, 'kind' => 'pdf' ) );
$check( 'MR-02 file: the download address, name, type and size; another kind gives nothing',
        $pdf && $pdf['url'] === '/content/download/7/file/a.pdf' && $pdf['mime'] === 'application/pdf' && $pdf['size'] === 10
        && $resolver->fetch( 'file', array( 'node_id' => 4, 'kind' => 'audio' ) ) === null, json_encode( $pdf ) );
$check( 'MR-03 lists: the children the repository gives; a location the reader may not see gives nothing; no repository, no media',
        count( $resolver->fetch( 'images', array( 'parent_node_id' => 2 ) ) ) === 2 && $resolver->fetch( 'image', array( 'node_id' => 13 ) ) === null
        && ( new MediaResolver() )->fetch( 'image', array( 'node_id' => 4 ) ) === null && ( new MediaResolver() )->fetch( 'files', array( 'parent_node_id' => 4 ) ) === array() );

echo ( $failures ? 'FAIL' : 'PASS' ) . " $checks checks, $failures failed\n";
exit( $failures ? 1 : 0 );
