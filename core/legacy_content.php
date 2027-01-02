<?php
/**
 * Exponential's side of the test: creates a class with attributes, content of it, edits it and adds a translation.
 * Runs inside Exponential, from its root directory:
 *
 *   php <path>/legacy_editing.php --run=<name>
 *   php bin/console --siteaccess=legacy_admin ezpublish:legacy:script <path>/legacy_editing.php --run=<name>
 *
 * Prints PASS or FAIL; exit code 0 or 1. The Platform edits the content afterwards (edit_content.php, "existing").
 */
require_once 'autoload.php';

$script = eZScript::instance( array( 'description' => 'Editing test', 'use-session' => false, 'use-modules' => true, 'use-extensions' => true ) );
$script->startup();
$options = $script->getOptions( '[run:]', '', array() );
$script->initialize();
$run = $options['run'];

$failed = 0;
$step = function( $name, $ok, $detail = '' ) use ( &$failed )
{
    echo $ok ? 'ok      ' : 'FAILED  ', $name, $ok || $detail === '' ? '' : ": $detail", "\n";
    $failed += $ok ? 0 : 1;
    return $ok;
};
$db = eZDB::instance();
eZUser::setCurrentlyLoggedInUser( eZUser::fetch( 14 ), 14 );
$languages = eZContentLanguage::prioritizedLanguageCodes();
$main = in_array( 'eng-GB', $languages ) ? 'eng-GB' : $languages[0];
$text = function( $id, $identifier, $language )
{
    eZContentObject::clearCache();
    $object = eZContentObject::fetch( $id );
    $map = $object ? $object->fetchDataMap( false, $language ) : array();
    return isset( $map[$identifier] ) ? (string)$map[$identifier]->attribute( 'data_text' ) : '(no such field)';
};

foreach ( array( "legacy_$run" => 'title' ) as $identifier => $field )
{
    $class = eZContentClass::fetchByIdentifier( $identifier );
    if ( !$class instanceof eZContentClass )
        continue;
    try
    {
        $object = eZContentFunctions::createAndPublishObject( array( 'class_identifier' => $identifier, 'parent_node_id' => 2,
            'remote_id' => "legacy-$run-$identifier", 'language' => $main, 'attributes' => array( $field => "First text $run" ) ) );
        $id = $object instanceof eZContentObject ? (int)$object->attribute( 'id' ) : 0;
        $count = $id ? (int)$db->arrayQuery( "SELECT COUNT(*) AS n FROM ezcontentobject_attribute WHERE contentobject_id = '$id'" )[0]['n'] : 0;
        if ( !$step( "$identifier created", $id > 0 && $text( $id, $field, $main ) === "First text $run", "object $id, $count attribute rows; " . $db->ErrorMessage ) )
            continue;
        eZContentFunctions::updateAndPublishObject( eZContentObject::fetch( $id ), array( 'attributes' => array( $field => "Second text $run" ), 'language' => $main ) );
        $step( "$identifier edited", $text( $id, $field, $main ) === "Second text $run", $text( $id, $field, $main ) );
        if ( !eZContentLanguage::fetchByLocale( 'ger-DE' ) )
            eZContentLanguage::addLanguage( 'ger-DE', 'Deutsch' );
        eZContentLanguage::setPrioritizedLanguages( array( $main, 'ger-DE' ) );
        eZContentFunctions::updateAndPublishObject( eZContentObject::fetch( $id ), array( 'attributes' => array( $field => "Deutscher Text $run" ), 'language' => 'ger-DE' ) );
        $step( "$identifier translated", $text( $id, $field, 'ger-DE' ) === "Deutscher Text $run" && $text( $id, $field, $main ) === "Second text $run", $text( $id, $field, 'ger-DE' ) );
    }
    catch ( Throwable $e )
    {
        $step( "$identifier created, edited and translated", false, get_class( $e ) . ': ' . $e->getMessage() );
    }
}
echo $failed ? "FAIL: $failed steps\n" : "PASS\n";
$script->shutdown( $failed ? 1 : 0 );
