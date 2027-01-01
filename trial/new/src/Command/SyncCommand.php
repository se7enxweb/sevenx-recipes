<?php

/**
 * @copyright Copyright (C) 1998 - 2026 Exponential Foundation and 7x; All rights reserved.
 * @license GNU General Public License v2.0 (or any later version)
 */

namespace Exponential\Platform\CustomTags\Command;

use DOMDocument;
use Exponential\Platform\CustomTags\Library\Library;
use Exponential\Platform\CustomTags\Translation\LabelTableLoader;
use Exponential\Platform\CustomTags\Translation\XliffCatalogue;
use Exponential\Platform\CustomTags\Twig\CustomTagsExtension;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\InputInterface;
use Symfony\Component\Console\Input\InputOption;
use Symfony\Component\Console\Output\OutputInterface;
use Symfony\Component\Yaml\Yaml;

/**
 * The library maintainer's one command to take over what the kernel library keeps outside its manifest, from a
 * checkout of the Exponential kernel (no installation needed):
 *
 * - the translated labels of every library tag, its attributes and their options, for every language the bundle
 *   ships (and any --locales given), as compact tables (custom_tags.<locale>.exptable, LabelTableLoader; English
 *   stays the keyed custom_tags.en.xliff): the kernel's catalogues share/translations-customtags/<locale>/translation.ts,
 *   share/translations/<locale>/translation.ts as their fallback, context content/customtags, finished messages
 *   only (the same lookup as ./console exp:customtag:export --labels). A label without a translation stays English.
 * - the texts of the tag templates ported from the kernel (exp_custom_tag_text() in the bundle's templates and the
 *   media scripts' button labels), from the contexts design/standard/content/datatype/customtag and
 *   content/customtags of the same catalogues, written to Resources/translations/custom_tags_texts.<locale>.exptable
 *   (the English list: custom_tags_texts.en.xliff).
 * - the consent providers: the kernel's provider table (kernel/classes/customtags/expcustomtagmediaproviders.php)
 *   and its allowed frame hosts (settings/content.ini [CustomTagSettings] ConsentFrameHosts[]), written to
 *   Resources/config/consent-providers.yaml.
 * - the scripts and the family stylesheets of the kernel library, copied unchanged (design/standard/javascript/
 *   customtags/*.js to Resources/public/js, design/standard/stylesheets/customtags/*.css to Resources/public/css),
 *   so the ported templates and the kernel's behavior stay in step. A file the kernel no longer has is reported,
 *   not removed.
 * - the toolbar icons: for every icon a library tag names, its symbol from the kernel's icon set
 *   (share/icons/bootstrap-icons, MIT), written after the family symbols to Resources/public/icons/custom-tags.svg,
 *   and the license text of the set next to it.
 *
 * It writes into the bundle's own Resources. The output has no timestamp: the same kernel gives the same bytes.
 *
 *   bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential
 *   bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential --locales=fr,it
 */
final class SyncCommand extends Command
{
    const LABEL_CONTEXT = 'content/customtags';

    /** The contexts of the template texts: the kernel's tag templates, then the custom tag catalogue (media texts) */
    const TEXT_CONTEXTS = array( 'design/standard/content/datatype/customtag', 'content/customtags' );

    /** The kernel's asset directories => the bundle's */
    const ASSETS = array( 'design/standard/javascript/customtags' => 'js', 'design/standard/stylesheets/customtags' => 'css' );

    /** The kernel's icon set */
    const ICONS = 'share/icons/bootstrap-icons';

    /** @var Library */
    private $library;
    /** @var string */
    private $prefix;
    /** @var string */
    private $bundleDir;

    /**
     * @param Library $library
     * @param string $translationPrefix
     * @param string $bundleDir the bundle's src directory
     */
    public function __construct( Library $library, $translationPrefix, $bundleDir )
    {
        $this->library = $library;
        $this->prefix = (string)$translationPrefix;
        $this->bundleDir = rtrim( (string)$bundleDir, '/' );
        parent::__construct( 'exponential:custom-tags:sync' );
    }

    protected function configure(): void
    {
        $this->setDescription( 'Take over the translated labels and the consent providers of the kernel library' )
             ->addOption( 'kernel', null, InputOption::VALUE_REQUIRED, 'a checkout of the Exponential kernel' )
             ->addOption( 'locales', null, InputOption::VALUE_REQUIRED, 'more languages to add, comma separated (de, fr, pt_BR or de=ger-DE; remembered in Resources/config/translation-locales.yaml)', '' )
             ->addOption( 'no-providers', null, InputOption::VALUE_NONE, 'leave the consent providers as they are' )
             ->addOption( 'no-assets', null, InputOption::VALUE_NONE, 'leave the scripts, stylesheets and icons as they are' );
    }

    protected function execute( InputInterface $input, OutputInterface $output ): int
    {
        $kernel = rtrim( (string)$input->getOption( 'kernel' ), '/' );
        if ( $kernel === '' || !is_dir( $kernel . '/share' ) )
        {
            $output->writeln( 'FAIL --kernel must name a checkout of the Exponential kernel' );
            return 2;
        }
        $failed = false;
        if ( !$input->getOption( 'no-providers' ) )
        {
            $failed = !$this->providers( $kernel, $output ) || $failed;
        }
        if ( !$input->getOption( 'no-assets' ) )
        {
            $failed = !$this->assets( $kernel, $output ) || $failed;
            $failed = !$this->icons( $kernel, $output ) || $failed;
        }
        $failed = !$this->translations( $kernel, (string)$input->getOption( 'locales' ), $output ) || $failed;
        return $failed ? 1 : 0;
    }

    /**
     * Copies the kernel library's scripts and family stylesheets unchanged.
     *
     * @param string $kernel
     * @param OutputInterface $output
     * @return bool
     */
    private function assets( $kernel, OutputInterface $output )
    {
        $ok = true;
        foreach ( self::ASSETS as $source => $target )
        {
            $extension = $target === 'js' ? 'js' : 'css';
            $files = glob( $kernel . '/' . $source . '/*.' . $extension ) ?: array();
            if ( !$files )
            {
                $output->writeln( "FAIL no kernel files in $kernel/$source" );
                $ok = false;
                continue;
            }
            $directory = $this->bundleDir . '/Resources/public/' . $target;
            if ( !is_dir( $directory ) && !mkdir( $directory, 0755, true ) )
            {
                $output->writeln( "FAIL $directory could not be created" );
                $ok = false;
                continue;
            }
            $names = array();
            $changed = 0;
            foreach ( $files as $file )
            {
                $name = basename( $file );
                if ( !preg_match( '/^[a-z0-9][a-z0-9_\-]*\.' . $extension . '$/', $name ) || $name === 'customtags.css' )
                {
                    continue;
                }
                $names[] = $name;
                $bytes = (string)file_get_contents( $file );
                $destination = $directory . '/' . $name;
                if ( is_file( $destination ) && (string)file_get_contents( $destination ) === $bytes )
                {
                    continue;
                }
                if ( file_put_contents( $destination, $bytes ) === false )
                {
                    $output->writeln( "FAIL $destination could not be written" );
                    $ok = false;
                    continue;
                }
                $changed++;
            }
            $stale = array();
            foreach ( glob( $directory . '/*.' . $extension ) ?: array() as $file )
            {
                $name = basename( $file );
                if ( $name !== 'customtags.css' && !in_array( $name, $names, true ) )
                {
                    $stale[] = $name;
                }
            }
            $output->writeln( 'PASS ' . count( $names ) . " kernel $target files in $directory ($changed changed)"
                              . ( $stale ? '; not in the kernel any more (remove by hand if unused): ' . implode( ', ', $stale ) : '' ) );
        }
        return $ok;
    }

    /**
     * Writes the symbols of the icons the library's tags name behind the bundle's own family symbols.
     *
     * @param string $kernel
     * @param OutputInterface $output
     * @return bool
     */
    private function icons( $kernel, OutputInterface $output )
    {
        $directory = $this->bundleDir . '/Resources/public/icons';
        $file = $directory . '/custom-tags.svg';
        $license = $kernel . '/' . self::ICONS . '/LICENSE';
        $lines = array();
        foreach ( explode( "\n", (string)file_get_contents( $file ) ) as $line )
        {
            if ( strpos( $line, '<svg ' ) === 0 || strpos( $line, '<symbol id="family-' ) === 0 )
            {
                $lines[] = $line;
            }
        }
        if ( !$lines || !is_file( $license ) )
        {
            $output->writeln( "FAIL $file or $license not found" );
            return false;
        }
        $names = array();
        foreach ( $this->library->definitions() as $definition )
        {
            $name = (string)$definition->get( 'icon', '' );
            if ( $name !== '' )
            {
                $names[$name] = $name;
            }
        }
        sort( $names, SORT_STRING );
        $missing = array();
        foreach ( $names as $name )
        {
            $source = $kernel . '/' . self::ICONS . '/svg/' . $name . '.svg';
            if ( !preg_match( '/^[a-z0-9\-]+$/', $name ) || !is_file( $source )
              || !preg_match( '#<svg[^>]* viewBox="([0-9. ]+)"[^>]*>(.*)</svg>#s', (string)file_get_contents( $source ), $match ) )
            {
                $missing[] = $name;
                continue;
            }
            $lines[] = '<symbol id="' . $name . '" viewBox="' . $match[1] . '" fill="currentColor">' . trim( preg_replace( '/\s*\n\s*/', '', $match[2] ) ) . '</symbol>';
        }
        if ( $missing )
        {
            $output->writeln( "FAIL $file left as it is, no symbol in the kernel for: " . implode( ', ', $missing ) );
            return false;
        }
        $lines[] = '</svg>';
        if ( file_put_contents( $file, implode( "\n", $lines ) . "\n" ) === false
          || file_put_contents( $directory . '/LICENSE-bootstrap-icons', (string)file_get_contents( $license ) ) === false )
        {
            $output->writeln( "FAIL $directory could not be written" );
            return false;
        }
        $output->writeln( 'PASS ' . count( $names ) . " tag icons in $file" );
        return true;
    }

    /**
     * The English texts the bundle's templates write through exp_custom_tag_text() and the media scripts' labels.
     *
     * @return string[]
     */
    private function templateTexts()
    {
        $texts = array_values( CustomTagsExtension::MEDIA_LABELS );
        $iterator = new \RecursiveIteratorIterator( new \RecursiveDirectoryIterator( $this->bundleDir . '/Resources/views', \FilesystemIterator::SKIP_DOTS ) );
        foreach ( $iterator as $file )
        {
            if ( substr( (string)$file, -5 ) !== '.twig' )
            {
                continue;
            }
            preg_match_all( "/exp_custom_tag_text\(\s*'((?:[^'\\\\]|\\\\.)*)'/", (string)file_get_contents( (string)$file ), $matches );
            foreach ( $matches[1] as $text )
            {
                $texts[] = stripcslashes( $text );
            }
        }
        $texts = array_values( array_unique( $texts ) );
        sort( $texts );
        return $texts;
    }

    /**
     * @param string $kernel
     * @param OutputInterface $output
     * @return bool
     */
    private function providers( $kernel, OutputInterface $output )
    {
        $file = $kernel . '/kernel/classes/customtags/expcustomtagmediaproviders.php';
        $ini = $kernel . '/settings/content.ini';
        if ( !is_file( $file ) || !is_file( $ini ) )
        {
            $output->writeln( "FAIL $file or $ini not found" );
            return false;
        }
        $table = self::providerTable( $file );
        if ( !$table )
        {
            $output->writeln( "FAIL no provider table in $file" );
            return false;
        }
        $providers = array();
        foreach ( $table as $id => $entry )
        {
            $patterns = array();
            foreach ( (array)$entry[1] as $pattern )
            {
                $patterns[] = array_values( array_map( 'strval', (array)$pattern ) );
            }
            $providers[(string)$id] = array( 'name' => (string)$entry[0], 'patterns' => $patterns );
        }
        ksort( $providers );
        $hosts = self::iniList( $ini, 'CustomTagSettings', 'ConsentFrameHosts' );
        $hosts = array_values( array_unique( array_map( 'strtolower', $hosts ) ) );
        sort( $hosts );
        $yaml = "# The consent providers of the library's third-party tags (consent: embed) and the hosts any consent frame may\n"
              . "# load from, taken over from the Exponential kernel library by exponential:custom-tags:sync. Do not edit: run the\n"
              . "# command again. A project adds its own hosts with exponential_platform_custom_tags.consent_frame_hosts.\n"
              . "# A pattern is matched (case-insensitive) from the start of the address, which may go on with / ? # or &. In a\n"
              . "# frame or link: {1}.. the captures, {u} the whole address URL-encoded, {u1}.. a capture URL-encoded, {host}\n"
              . "# the site's host name, {h} the host of the address, {url} the address as given.\n"
              . Yaml::dump( array( 'frame_hosts' => $hosts, 'providers' => $providers ), 5, 4 );
        $target = $this->bundleDir . '/Resources/config/consent-providers.yaml';
        if ( file_put_contents( $target, $yaml ) === false )
        {
            $output->writeln( "FAIL $target could not be written" );
            return false;
        }
        $output->writeln( 'PASS ' . count( $providers ) . ' consent providers and ' . count( $hosts ) . " frame hosts written to $target" );
        return true;
    }

    /**
     * @param string $kernel
     * @param string $extra --locales
     * @param OutputInterface $output
     * @return bool
     */
    private function translations( $kernel, $extra, OutputInterface $output )
    {
        $directory = $this->bundleDir . '/Resources/translations';
        $localeFile = $this->bundleDir . '/Resources/config/translation-locales.yaml';
        $remembered = is_file( $localeFile ) ? Yaml::parse( (string)file_get_contents( $localeFile ) ) : array();
        $remembered = isset( $remembered['locales'] ) && is_array( $remembered['locales'] ) ? $remembered['locales'] : array();
        $wanted = array();
        foreach ( LabelTableLoader::locales( $directory ) as $locale )
        {
            $wanted[$locale] = isset( $remembered[$locale] ) ? (string)$remembered[$locale] : '';
        }
        foreach ( array_filter( array_map( 'trim', explode( ',', $extra ) ), 'strlen' ) as $item )
        {
            $parts = explode( '=', $item, 2 );
            if ( !preg_match( '/^[a-z]{2,3}(?:_[A-Z]{2})?$/', $parts[0] ) || $parts[0] === 'en' )
            {
                $output->writeln( "FAIL locale '{$parts[0]}' is not a Symfony locale (de, pt_BR) other than en" );
                return false;
            }
            $wanted[$parts[0]] = isset( $parts[1] ) ? $parts[1] : '';
        }
        ksort( $wanted );
        $catalogues = self::kernelCatalogues( $kernel );
        $english = array();
        foreach ( $this->library->definitions() as $definition )
        {
            $english += ( new XliffCatalogue( $this->prefix ) )->keys( $definition );
        }
        $texts = $this->templateTexts();
        $ok = true;

        // English: the keyed catalogue every other language falls back to, and the list of template texts
        $file = $directory . '/custom_tags.en.xliff';
        $messages = is_file( $file ) ? XliffCatalogue::read( $file ) : array();
        $textFile = $directory . '/' . CustomTagsExtension::TEXT_DOMAIN . '.en.xliff';
        if ( file_put_contents( $file, XliffCatalogue::write( 'en', $english + $messages ) ) === false
             || file_put_contents( $textFile, XliffCatalogue::write( 'en', array_combine( $texts, $texts ), CustomTagsExtension::TEXT_DOMAIN ) ) === false )
        {
            $output->writeln( "FAIL $file or $textFile could not be written" );
            return false;
        }
        $output->writeln( 'PASS en: ' . count( $english ) . ' library labels and ' . count( $texts ) . " template texts written to $file and $textFile" );

        // Other languages: compact tables of English text => translation (LabelTableLoader)
        $labelTexts = array_values( array_unique( $english ) );
        foreach ( $wanted as $locale => $kernelLocale )
        {
            if ( $kernelLocale === '' )
            {
                $kernelLocale = self::kernelLocale( $locale, $catalogues );
            }
            if ( $kernelLocale === '' || !isset( $catalogues[$kernelLocale] ) )
            {
                $output->writeln( "FAIL no kernel catalogue for $locale (name it: --locales=$locale=<kernel locale>)" );
                $ok = false;
                continue;
            }
            $labels = self::labels( $kernel, $kernelLocale );
            $labelTable = array();
            foreach ( $labelTexts as $text )
            {
                if ( isset( $labels[$text] ) )
                {
                    $labelTable[$text] = $labels[$text];
                }
            }
            $textTranslations = self::labels( $kernel, $kernelLocale, self::TEXT_CONTEXTS );
            $textTable = array();
            foreach ( $texts as $text )
            {
                if ( isset( $textTranslations[$text] ) )
                {
                    $textTable[$text] = $textTranslations[$text];
                }
            }
            $labelFile = $directory . '/custom_tags.' . $locale . '.' . LabelTableLoader::FORMAT;
            $textFile = $directory . '/' . CustomTagsExtension::TEXT_DOMAIN . '.' . $locale . '.' . LabelTableLoader::FORMAT;
            if ( file_put_contents( $labelFile, LabelTableLoader::write( $labelTable ) ) === false
                 || file_put_contents( $textFile, LabelTableLoader::write( $textTable ) ) === false )
            {
                $output->writeln( "FAIL $labelFile or $textFile could not be written" );
                $ok = false;
                continue;
            }
            $remembered[$locale] = $kernelLocale;
            $output->writeln( "PASS $locale (kernel $kernelLocale): " . count( $labelTable ) . ' of ' . count( $labelTexts ) . ' label texts and '
                              . count( $textTable ) . ' of ' . count( $texts ) . " template texts translated, written to $labelFile" );
        }
        ksort( $remembered );
        $yaml = "# Bundle locale => kernel locale of each translation table (written by exponential:custom-tags:sync)\n"
              . Yaml::dump( array( 'locales' => $remembered ), 2, 4 );
        if ( file_put_contents( $localeFile, $yaml ) === false )
        {
            $output->writeln( "FAIL $localeFile could not be written" );
            $ok = false;
        }
        return $ok;
    }

    /**
     * The kernel locales with a catalogue and the language each declares (de_DE).
     *
     * @param string $kernel
     * @return string[] kernel locale => language of the catalogue
     */
    private static function kernelCatalogues( $kernel )
    {
        $out = array();
        foreach ( array( 'translations-customtags', 'translations' ) as $dir )
        {
            foreach ( glob( $kernel . '/share/' . $dir . '/*/translation.ts' ) ?: array() as $file )
            {
                $locale = basename( dirname( $file ) );
                if ( isset( $out[$locale] ) )
                {
                    continue;
                }
                $head = (string)file_get_contents( $file, false, null, 0, 400 );
                $out[$locale] = preg_match( '/<TS[^>]*\blanguage="([A-Za-z_\-]+)"/', $head, $m ) ? str_replace( '-', '_', $m[1] ) : '';
            }
        }
        ksort( $out );
        return $out;
    }

    /**
     * The kernel locale of a Symfony locale: the catalogue whose language is exactly it (pt_BR), else de_DE for de,
     * else the first whose language starts with it.
     *
     * @param string $locale
     * @param string[] $catalogues
     * @return string
     */
    private static function kernelLocale( $locale, array $catalogues )
    {
        $candidates = array( $locale );
        if ( strpos( $locale, '_' ) === false )
        {
            $candidates[] = $locale . '_' . strtoupper( $locale );
        }
        foreach ( $candidates as $candidate )
        {
            foreach ( $catalogues as $kernelLocale => $language )
            {
                if ( $language === $candidate )
                {
                    return $kernelLocale;
                }
            }
        }
        foreach ( $catalogues as $kernelLocale => $language )
        {
            if ( strpos( $language, $locale . '_' ) === 0 )
            {
                return $kernelLocale;
            }
        }
        return '';
    }

    /**
     * The finished translations of the label context: the custom tag catalogue first, the general one as fallback
     * (the general one is read first and the custom tag catalogue replaces what it has).
     *
     * @param string $kernel
     * @param string $kernelLocale
     * @param string[] $contexts the contexts to read; a later one replaces what an earlier one has
     * @return string[] English source => translation
     */
    private static function labels( $kernel, $kernelLocale, array $contexts = array( self::LABEL_CONTEXT ) )
    {
        $table = array();
        foreach ( array( 'translations', 'translations-customtags' ) as $dir )
        {
            $file = $kernel . '/share/' . $dir . '/' . $kernelLocale . '/translation.ts';
            if ( is_file( $file ) )
            {
                $table = array_replace( $table, self::parseTs( $file, $contexts ) );
            }
        }
        return $table;
    }

    /**
     * @param string $file a Qt Linguist catalogue
     * @param string[] $contexts
     * @return string[] source => translation (no DTD, no entities, no network; a later message wins, as in the
     *                  kernel's exp:customtag:export --labels)
     */
    private static function parseTs( $file, array $contexts )
    {
        $document = new DOMDocument();
        $previous = libxml_use_internal_errors( true );
        $ok = $document->loadXML( (string)preg_replace( '/<!DOCTYPE[^>]*>/i', '', (string)file_get_contents( $file ) ), LIBXML_NONET );
        libxml_clear_errors();
        libxml_use_internal_errors( $previous );
        $table = array();
        if ( !$ok )
        {
            return $table;
        }
        $byContext = array_fill_keys( $contexts, array() );
        foreach ( $document->getElementsByTagName( 'context' ) as $context )
        {
            $name = $context->getElementsByTagName( 'name' )->item( 0 );
            if ( !$name || !isset( $byContext[trim( $name->textContent )] ) )
            {
                continue;
            }
            $current = trim( $name->textContent );
            foreach ( $context->getElementsByTagName( 'message' ) as $message )
            {
                $source = $message->getElementsByTagName( 'source' )->item( 0 );
                $translation = $message->getElementsByTagName( 'translation' )->item( 0 );
                if ( !$source || !$translation || $translation->textContent === ''
                     || in_array( $translation->getAttribute( 'type' ), array( 'unfinished', 'obsolete', 'vanished' ), true ) )
                {
                    continue;
                }
                $byContext[$current][$source->textContent] = $translation->textContent;
            }
        }
        foreach ( $byContext as $messages )
        {
            $table = array_replace( $table, $messages );
        }
        return $table;
    }

    /**
     * The provider table of the kernel class, read without running the kernel (the file declares only the class).
     *
     * @param string $file
     * @return array
     */
    private static function providerTable( $file )
    {
        if ( !class_exists( 'expCustomTagMediaProviders', false ) )
        {
            require_once $file;
        }
        return class_exists( 'expCustomTagMediaProviders', false ) && defined( 'expCustomTagMediaProviders::PROVIDERS' )
            ? (array)constant( 'expCustomTagMediaProviders::PROVIDERS' ) : array();
    }

    /**
     * The values of an array setting of a plain INI file (Name[]=value lines in one [Section]).
     *
     * @param string $file
     * @param string $section
     * @param string $name
     * @return string[]
     */
    private static function iniList( $file, $section, $name )
    {
        $out = array();
        $current = '';
        foreach ( (array)file( $file, FILE_IGNORE_NEW_LINES ) as $line )
        {
            $line = trim( (string)$line );
            if ( preg_match( '/^\[([^\]]+)\]$/', $line, $m ) )
            {
                $current = $m[1];
                continue;
            }
            if ( $current !== $section || strpos( $line, $name . '[]' ) !== 0 )
            {
                continue;
            }
            $value = trim( (string)substr( $line, strlen( $name . '[]' ) ) );
            if ( $value === '' )
            {
                $out = array();
                continue;
            }
            if ( $value[0] === '=' && trim( substr( $value, 1 ) ) !== '' )
            {
                $out[] = trim( substr( $value, 1 ) );
            }
        }
        return $out;
    }
}
