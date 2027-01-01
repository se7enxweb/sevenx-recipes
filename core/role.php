<?php // role.php setup|look <state file>: run in a project. Two users, each with one role whose state/assign policy is limited (Subtree, Node) to the folder "inside"
use Ibexa\Contracts\Core\Repository\Values\Content\Query; 
require getcwd() . '/vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv(getcwd() . '/.env');
$k = new App\Kernel($_SERVER['APP_ENV'] ?? 'prod', false); $k->boot(); $c = $k->getContainer(); $r = $c->get('ibexa.api.repository'); $db = $c->get('doctrine')->getConnection();
$us = $r->getUserService(); $cs = $r->getContentService(); $ls = $r->getLocationService(); $os = $r->getObjectStateService(); $rs = $r->getRoleService(); $pr = $r->getPermissionResolver(); $f = $argv[2];
$t5 = in_array('ibexa_policy', (method_exists($db, 'createSchemaManager') ? $db->createSchemaManager() : $db->getSchemaManager())->listTableNames(), true); $lim = $t5 ? 'ibexa_policy_limitation' : 'ezpolicy_limitation'; $val = $lim . '_value';
function tap($us, $i) { $x = $us->newUserGroupCreateStruct("eng-GB"); $x->setField("name", "Trial " . $i); return $x; }
if ($argv[1] === 'setup') {
    $pr->setCurrentUserReference($us->loadUserByLogin('admin')); $s = [];
    $ct = $r->getContentTypeService()->loadContentTypeByIdentifier('folder');
    foreach (['inside', 'outside'] as $n) { $x = $cs->newContentCreateStruct($ct, 'eng-GB'); $x->setField('name', $n); $v = $cs->publishVersion($cs->createContent($x, [$ls->newLocationCreateStruct(2)])->versionInfo); $s[$n] = $v->id; $loc[$n] = $ls->loadLocation($v->contentInfo->mainLocationId); }
    $g = $os->newObjectStateGroupCreateStruct('trial'); $g->defaultLanguageCode = 'eng-GB'; $g->names = ['eng-GB' => 'Trial']; $g->descriptions = ['eng-GB' => '']; $g = $os->createObjectStateGroup($g); $s['group'] = $g->id;
    foreach (['one', 'two'] as $n) { $x = $os->newObjectStateCreateStruct($n); $x->defaultLanguageCode = 'eng-GB'; $x->names = ['eng-GB' => $n]; $x->descriptions = ['eng-GB' => '']; $x->priority = 0; $s[$n] = $os->createObjectState($g, $x)->id; }
    foreach (['Subtree' => $loc['inside']->pathString, 'Node' => (string)$loc['inside']->id] as $i => $v) {
        $u = $us->newUserCreateStruct('trial' . strtolower($i), 'trial' . strtolower($i) . '@example.com', 'Pub1ish-' . bin2hex(random_bytes(6)), 'eng-GB'); $u->setField('first_name', 'T'); $u->setField('last_name', $i); $ug = $us->createUserGroup(tap($us, $i), $us->loadUserGroup(4)); $u = $us->createUser($u, [$ug]); $s[$i] = $u->id;
        $x = $rs->newRoleCreateStruct('Trial ' . $i); $x->addPolicy($rs->newPolicyCreateStruct('content', 'read')); $x->addPolicy($rs->newPolicyCreateStruct('state', 'assign')); $d = $rs->createRole($x); $rs->publishRoleDraft($d); $role = $rs->loadRoleByIdentifier('Trial ' . $i); $rs->assignRoleToUserGroup($role, $ug);
        foreach ($role->getPolicies() as $p) { if ($p->module === 'state') {
            // the API refuses such a limitation since 4.6.4, so it is written as an older version or Exponential wrote it
            $db->insert($lim, ['identifier' => $i, 'policy_id' => $p->id]); $id = $db->fetchOne("SELECT MAX(id) FROM $lim"); $db->insert($val, ['limitation_id' => $id, 'value' => $v]); } }
    }
    file_put_contents($f, json_encode($s)); echo "users, roles and folders are there\n"; exit;
}
$s = json_decode(file_get_contents($f), true);
echo '   limitations stored on state/assign: ', implode(', ', $db->fetchFirstColumn('SELECT l.identifier FROM ' . $lim . ' l JOIN ' . ($t5 ? 'ibexa_policy' : 'ezpolicy') . " p ON p.id=l.policy_id WHERE p.module_name='state' AND p.function_name='assign' ORDER BY l.identifier")) ?: 'none', "\n";
foreach (['Subtree', 'Node'] as $i) { foreach (['inside', 'outside'] as $n) {
    $r->sudo(fn () => $os->setContentState($cs->loadContentInfo($s[$n]), $os->loadObjectStateGroup($s['group']), $os->loadObjectState($s['one'])));
    $pr->setCurrentUserReference($us->loadUser($s[$i]));
    try { $os->setContentState($cs->loadContentInfo($s[$n]), $os->loadObjectStateGroup($s['group']), $os->loadObjectState($s['two'])); $a = 'ALLOWED'; } catch (Throwable $e) { $a = 'refused, ' . (new ReflectionClass($e))->getShortName() . ': ' . substr($e->getMessage(), 0, 110); }
    echo "   Platform,    limited by $i, content $n: $a\n"; } }
if (($argv[3] ?? '') === 'legacy' && $c->has('ezpublish_legacy.kernel')) {
    $x = $c->get('ezpublish_legacy.kernel')(); $x->runCallback(function () use ($s) { eZUser::cleanupCache(); foreach (['Subtree', 'Node'] as $i) { $u = eZUser::fetch($s[$i]); foreach (['inside', 'outside'] as $n) { $o = eZContentObject::fetch($s[$n]); $l = array_map('intval', $o->allowedAssignStateIDList($u)); echo "   Exponential, limited by $i, content $n: ", in_array((int)$s['two'], $l, true) ? 'ALLOWED' : 'refused', "\n"; } } }, false, false);
}
