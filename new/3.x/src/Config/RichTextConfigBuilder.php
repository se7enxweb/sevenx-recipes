<?php

/**
 * @copyright Copyright (C) 1998 - 2026 Exponential Foundation and 7x; All rights reserved.
 * @license GNU General Public License v2.0 (or any later version)
 */

namespace Exponential\Platform\CustomTags\Config;

use Exponential\Platform\CustomTags\Library\Definition;
use Exponential\Platform\CustomTags\Library\Library;
use Exponential\Platform\CustomTags\Library\TypeMap;

/**
 * Writes the rich text configuration of the library: the custom_tags definitions, the list of tags the editor
 * offers and the editor toolbar entries. Nobody writes per-tag rich text yaml by hand; it is all generated here.
 */
final class RichTextConfigBuilder
{
    const ICON_SPRITE = '/bundles/exponentialplatformcustomtags/icons/custom-tags.svg';

    /** The same file in the bundle: only the symbols it holds are named in the configuration */
    const ICON_FILE = '/Resources/public/icons/custom-tags.svg';

    /** @var bool[]|null the symbols of ICON_FILE by id */
    private static $symbols;

    /** @var Library */
    private $library;
    /** @var string */
    private $designNamespace;
    /** @var string ckeditor5, alloyeditor (toolbars per siteaccess) or alloyeditor-admin-ui (2.5: toolbars from the admin UI) */
    private $editor;
    /** @var string[] */
    private $colorTokens;

    /**
     * @param Library $library
     * @param string $designNamespace
     * @param string $editor
     * @param string[] $colorTokens
     */
    public function __construct( Library $library, $designNamespace, $editor, array $colorTokens )
    {
        $this->library = $library;
        $this->designNamespace = (string)$designNamespace;
        $this->editor = (string)$editor;
        $this->colorTokens = $colorTokens;
    }

    /**
     * The custom_tags mapping of the rich text semantic configuration: every tag and every alias (an alias is a
     * tag entry of its own with the same template, so stored content written with it renders and validates).
     *
     * @return array
     */
    public function customTags()
    {
        $out = array();
        foreach ( $this->library->definitions() as $id => $definition )
        {
            $entry = $this->entry( $definition );
            $out[$id] = $entry;
            $aliasEntry = $entry;
            foreach ( (array)$definition->get( 'attribute_aliases', array() ) as $attributeAlias => $target )
            {
                // content stored under an alias may carry the alias attribute names: accept them there
                if ( isset( $entry['attributes'][$target] ) && !isset( $aliasEntry['attributes'][$attributeAlias] ) )
                {
                    $aliasEntry['attributes'][$attributeAlias] = array( 'required' => false ) + $entry['attributes'][$target];
                    unset( $aliasEntry['attributes'][$attributeAlias]['default_value'] );
                    // either name may carry the value: the platform's own check cannot know that, the library's
                    // validator checks the required value under both names
                    $aliasEntry['attributes'][$target]['required'] = false;
                }
            }
            foreach ( $definition->aliases() as $alias )
            {
                $out[$alias] = $aliasEntry;
            }
        }
        ksort( $out );
        return $out;
    }

    /**
     * The siteaccess fieldtype settings for the editor: the offered tags and their toolbar entries.
     *
     * @param string[] $offered tag ids
     * @return array
     */
    public function editorSettings( array $offered )
    {
        $settings = array( 'custom_tags' => array_values( $offered ) );
        if ( $this->editor === 'ckeditor5' )
        {
            $buttons = array();
            $priority = count( $offered ) * 10;
            foreach ( $offered as $id )
            {
                $buttons[$id] = array( 'priority' => $priority );
                $priority -= 10;
            }
            $settings['toolbar'] = array( 'custom_tags_group' => array( 'priority' => 5, 'buttons' => $buttons ) );
        }
        elseif ( $this->editor === 'alloyeditor' )
        {
            // the button that inserts a tag: block tags in the add menu, inline tags in the toolbar of selected text,
            // both after the editor's own buttons
            $toolbars = array();
            $insert = array( 'ezadd' => array(), 'text' => array() );
            $priority = 0;
            foreach ( $offered as $id )
            {
                $definition = $this->library->resolve( $id );
                $insert[$definition && $definition->isInline() ? 'text' : 'ezadd'][$id] = array( 'priority' => --$priority );
                $toolbars[$id] = array( 'buttons' => $definition && $definition->isInline()
                    ? array( 'ezcustomtagedit' => array( 'priority' => 20 ), 'ezblockremove' => array( 'priority' => 10 ) )
                    : array( 'ezmoveup' => array( 'priority' => 80 ), 'ezmovedown' => array( 'priority' => 70 ),
                             'ezcustomtagedit' => array( 'priority' => 60 ), 'ezanchor' => array( 'priority' => 50 ),
                             'ezembedleft' => array( 'priority' => 40 ), 'ezembedcenter' => array( 'priority' => 30 ),
                             'ezembedright' => array( 'priority' => 20 ), 'ezblockremove' => array( 'priority' => 10 ) ) );
            }
            foreach ( array_filter( $insert ) as $toolbar => $buttons )
            {
                $toolbars[$toolbar] = array( 'buttons' => $buttons );
            }
            $settings['toolbars'] = $toolbars;
        }
        return $settings;
    }

    /**
     * @param Definition $definition
     * @return array
     */
    private function entry( Definition $definition )
    {
        $attributes = array();
        foreach ( $definition->attributes() as $name => $attribute )
        {
            $spec = array( 'type' => TypeMap::platformType( $attribute ), 'required' => $attribute->isRequired() );
            $default = TypeMap::defaultValue( $attribute );
            if ( $default !== null )
            {
                $spec['default_value'] = $default;
            }
            if ( $spec['type'] === 'choice' )
            {
                $spec['choices'] = TypeMap::choices( $attribute, $this->colorTokens );
            }
            $attributes[$name] = $spec;
        }
        return array(
            'template' => $definition->template( $this->designNamespace ),
            'icon' => self::ICON_SPRITE . '#' . self::icon( $definition ),
            'is_inline' => $definition->isInline(),
            'attributes' => $attributes,
        );
    }

    /**
     * The symbol of a tag: its own icon, else the icon of its family, else the general one. A name the icon file
     * does not hold (a project's own tag or family) would leave an empty button in the toolbar.
     *
     * @param Definition $definition
     * @return string
     */
    private static function icon( Definition $definition )
    {
        $symbols = self::symbols();
        foreach ( array( (string)$definition->get( 'icon', '' ), 'family-' . $definition->family() ) as $name )
        {
            if ( isset( $symbols[$name] ) )
            {
                return $name;
            }
        }
        return 'family-general';
    }

    /**
     * @return bool[] true by symbol id
     */
    private static function symbols()
    {
        if ( self::$symbols === null )
        {
            preg_match_all( '/<symbol id="([^"]+)"/', (string)file_get_contents( dirname( __DIR__ ) . self::ICON_FILE ), $matches );
            self::$symbols = array_fill_keys( $matches[1], true );
        }
        return self::$symbols;
    }
}
