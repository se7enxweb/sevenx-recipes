<?php
/** A product with options, as the administration of Exponential stores it. Runs in Exponential: bin/console exponential:legacy:script */
$cli = eZCLI::instance();
$script = eZScript::instance( array( 'use-session' => false, 'use-modules' => false, 'use-extensions' => true ) );
$script->startup();
$script->getOptions();
$script->initialize();
eZUser::setCurrentlyLoggedInUser( eZUser::fetchByName( 'admin' ), 14 );
$language = eZContentObject::defaultLanguage();
$class = eZContentClass::create( false, array( 'identifier' => 'trial_product', 'name' => 'Trial product', 'contentobject_name' => '<name>' ), $language );
$class->store();
$id = $class->attribute( 'id' );
eZContentClassClassGroup::create( $id, $class->attribute( 'version' ), 1, 'Content' )->store();
$attributes = array();
foreach ( array( 'name' => 'ezstring', 'size' => 'ezoption' ) as $identifier => $type )
{
    $attribute = eZContentClassAttribute::create( $id, $type, array( 'identifier' => $identifier, 'name' => ucfirst( $identifier ) ), $language );
    $attribute->dataType()->initializeClassAttribute( $attribute );
    $attribute->store();
    $attributes[] = $attribute;
}
$class->storeDefined( $attributes );
$object = eZContentFunctions::createAndPublishObject( array( 'parent_node_id' => 385, 'class_identifier' => 'trial_product', 'language' => $language,
    'attributes' => array( 'name' => 'Numbat shirt', 'size' => 'Numbat size|small|0|large|5' ) ) );
if ( !$object instanceof eZContentObject )
{
    $cli->error( 'WRONG: no product' );
    $script->shutdown( 1 );
}
$id = $object->attribute( 'id' );
eZContentObject::clearCache( array( $id ) );
$object = eZContentObject::fetch( $id );
$map = $object->dataMap();
$node = $object->mainNode();
$cli->output( 'stored: object ' . $id . ' status ' . $object->attribute( 'status' ) . ' version ' . $object->attribute( 'current_version' ) . ' nodes ' . count( $object->assignedNodes() ) . ' fields ' . implode( ',', array_keys( $map ) ) );
if ( !$node instanceof eZContentObjectTreeNode || !isset( $map['size'] ) )
{
    $cli->error( 'WRONG: the product is not complete' );
    $script->shutdown( 1 );
}
$cli->output( 'product: object ' . $object->attribute( 'id' ) . ' node ' . $node->attribute( 'node_id' ) . ' stored options ' . count( $map['size']->content()->attribute( 'option_list' ) ) . ' address /' . $node->attribute( 'url_alias' ) );
$script->shutdown( 0 );
