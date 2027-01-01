<?php // the Exponential 6 side: --do=state|lock --id=<object id>; also how the sub-items list shows it
require_once 'autoload.php';
$script = eZScript::instance( array( 'description' => 'lock check', 'use-session' => false, 'use-modules' => true, 'use-extensions' => true ) );
$script->startup(); $o = $script->getOptions( '[do:][id:]', '', array() ); $script->initialize();
eZUser::setCurrentlyLoggedInUser( eZUser::fetch( 14 ), 14 );
$object = eZContentObject::fetch( (int)$o['id'] );
if ( !$object ) { echo "  Exponential 6: no object {$o['id']}\n"; $script->shutdown( 1 ); }
$lockGroup = null;
foreach ( eZContentObjectStateGroup::fetchByOffset( 100, 0 ) as $g )
{
    echo '  Exponential 6, group ', $g->attribute( 'id' ), '=', $g->attribute( 'identifier' ), ', belongs to the system: ', $g->isInternal() ? 'yes' : 'no', "\n";
    if ( substr( $g->attribute( 'identifier' ), -5 ) === '_lock' ) $lockGroup = $g;
}
echo '  Exponential 6, limits offered for roles: ', implode( ', ', array_column( (array)eZContentObjectStateGroup::limitations(), 'name' ) ) ?: 'none', "\n";
if ( $o['do'] === 'lock' && $lockGroup )
    foreach ( $lockGroup->attribute( 'states' ) as $s )
        if ( $s->attribute( 'identifier' ) === 'locked' ) eZContentOperationCollection::updateObjectState( $object->attribute( 'id' ), array( $s->attribute( 'id' ) ) );
eZContentObject::clearCache(); $object = eZContentObject::fetch( (int)$o['id'] ); $node = $object->attribute( 'main_node' );
echo '  Exponential 6, object ', $o['id'], ': ', implode( ', ', $object->stateIdentifierArray() ), "\n";
$ini = eZINI::instance( 'subitemscolumns.ini' );
if ( class_exists( 'expSubitemsObjectColumn' ) )
{
    $c = new expSubitemsObjectColumn( 'locked', $ini->group( 'Column_locked' ) ); echo '  Exponential 6, column Locked: ', var_export( $c->value( $node ), true ), "\n";
    $tpl = eZTemplate::factory(); $tpl->setVariable( 'node', $node ); $tpl->setVariable( 'column', array() ); $tpl->setVariable( 'key', 'statusbadge' );
    echo '  Exponential 6, badge: ', trim( strip_tags( $tpl->fetch( 'design:subitems/columns/statusbadge.tpl' ) ) ), "\n";
}
else echo "  Exponential 6: this version has no such columns\n";
$script->shutdown( 0 );
