<?php // the Exponential 6 side: --do=state|lock --id=<object id>; also how the sub-items list shows it
require_once 'autoload.php';
$script = eZScript::instance( array( 'description' => 'lock check', 'use-session' => false, 'use-modules' => true, 'use-extensions' => true ) );
$script->startup(); $o = $script->getOptions( '[do:][id:][user:]', '', array() ); $script->initialize();
eZUser::setCurrentlyLoggedInUser( eZUser::fetch( 14 ), 14 );
$object = eZContentObject::fetch( (int)$o['id'] );
if ( !$object ) { echo "  Exponential 6: no object {$o['id']}\n"; $script->shutdown( 1 ); }
$lockGroup = null;
// the stored list of role limits is made anew, so that it belongs to the present name
$h = eZExpiryHandler::instance(); $h->setTimestamp( 'state-limitations', time() + 5 ); $h->store();
foreach ( eZContentObjectStateGroup::fetchByOffset( 100, 0 ) as $g )
{
    echo '  Exponential 6, group ', $g->attribute( 'id' ), '=', $g->attribute( 'identifier' ), ', belongs to the system: ', $g->isInternal() ? 'yes' : 'no', "\n";
    if ( substr( $g->attribute( 'identifier' ), -5 ) === '_lock' ) $lockGroup = $g;
}
echo '  Exponential 6, limits offered for roles: ', implode( ', ', array_column( (array)eZContentObjectStateGroup::limitations(), 'name' ) ) ?: 'none', "\n";
if ( $o['do'] === 'role' && $lockGroup )
{
    // a role as an earlier release could make it: content/read, limited to not locked content of a section
    $v = (int)$o['user']; $rn = 'Lock check role ' . $v;
    $role = eZRole::fetchByName( $rn );
    if ( !$role )
    {
        $role = eZRole::create( $rn ); $role->store(); $locked = (int)$lockGroup->stateByIdentifier( 'locked' )->attribute( 'id' ); $id = (int)$lockGroup->stateByIdentifier( 'not_locked' )->attribute( 'id' );
        if ( $v ) $role->appendPolicy( 'state', 'assign', array( 'NewState' => $v === 1 ? array( $id, $locked ) : array( $locked ), 'Section' => array( 1 ) ) );
        else $role->appendPolicy( 'content', 'read', array( 'StateGroup_' . $lockGroup->attribute( 'identifier' ) => array( $id ), 'Section' => array( 1 ) ) );
        echo 'role ', $role->attribute( 'id' ), "\n";
    }
    foreach ( eZRole::fetch( $role->attribute( 'id' ) )->policyList() as $p )
    {
        $l = array(); foreach ( $p->limitationList() as $x ) $l[] = $x->attribute( 'identifier' ) . '=' . $x->allValuesAsString();
        sort( $l ); echo '  Exponential 6, the role: ', $p->attribute( 'module_name' ), '/', $p->attribute( 'function_name' ), ' ', implode( '; ', $l ), "\n";
    }
}
if ( $o['do'] === 'editor' && $lockGroup )
{
    $ids = array(); foreach ( $lockGroup->attribute( 'states' ) as $s ) $ids[$s->attribute( 'identifier' )] = (int)$s->attribute( 'id' );
    $roles = array( 'any state' => array(), 'limited to the section' => array( 'Section' => array( (int)$object->attribute( 'section_id' ) ) ), 'limited to these new states' => array( 'NewState' => array_values( $ids ) ) );
    foreach ( $roles as $name => $limit )
    {
        $role = eZRole::create( 'Lock check ' . $name ); $role->store(); $role->appendPolicy( 'state', 'assign', $limit ); $role->assignToUser( (int)$o['user'] );
        eZUser::purgeUserCacheByUserId( (int)$o['user'] ); eZRole::expireCache(); eZUser::cleanup();
        $u = eZUser::fetch( (int)$o['user'] ); eZUser::setCurrentlyLoggedInUser( $u, (int)$o['user'] );
        $access = $u->hasAccessTo( 'state', 'assign' ); eZContentObject::clearCache(); $object = eZContentObject::fetch( (int)$o['id'] );
        $may = array_map( 'intval', (array)$object->attribute( 'allowed_assign_state_id_list' ) );
        eZContentOperationCollection::updateObjectState( $object->attribute( 'id' ), array( $ids['locked'] ) ); eZContentObject::clearCache(); $object = eZContentObject::fetch( (int)$o['id'] );
        echo "  Exponential 6, editor, $name (access {$access['accessWord']}): lock offered: ", in_array( $ids['locked'], $may, true ) ? 'yes' : 'no', ', after the attempt: ', implode( ', ', $object->stateIdentifierArray() ), "\n";
        eZUser::setCurrentlyLoggedInUser( eZUser::fetch( 14 ), 14 );
        $object->assignState( eZContentObjectState::fetchById( $ids['not_locked'] ) );
        eZRole::removeRole( $role->attribute( 'id' ) ); eZRole::expireCache();
    }
}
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
