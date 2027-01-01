<?php // platform.php groups | lock <content id> | state <content id> | user <file>: the Platform side
require getcwd() . '/vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv(getcwd() . '/.env');
$k = new App\Kernel($_SERVER['APP_ENV'], false); $k->boot(); [, $m, $a] = $argv + [2 => null];
try { $k->getContainer()->get('ezpublish.api.repository')->sudo(static function ($r) use ($m, $a): void {
    $s = $r->getObjectStateService(); $c = $r->getContentService();
    $groups = []; foreach ($s->loadObjectStateGroups() as $g) { $groups[] = $g; }
    if ($m === 'groups') {
        echo '  Platform, all groups: ', implode(', ', array_map(static fn ($g) => $g->id . '=' . $g->identifier, $groups)), "\n";
        foreach (['ez_lock', 'ibexa_lock'] as $n) { try { $s->loadObjectStateGroupByIdentifier($n); echo "  Platform, asked for $n: found\n"; } catch (Throwable $e) { echo "  Platform, asked for $n: ", (new ReflectionClass($e))->getShortName(), "\n"; } }
    } elseif ($m === 'user' || $m === 'editor') {
        $l = 'lock-check-' . bin2hex(random_bytes(4)); $p = 'Aa1!' . bin2hex(random_bytes(12)); $u = $r->getUserService(); $x = $u->newUserCreateStruct($l, $l . '@example.com', $p, 'eng-GB'); $x->setField('first_name', 'Lock'); $x->setField('last_name', 'Check');
        $g = $m === 'editor' ? [$u->loadUserGroup(4)] : $u->loadUserGroupsOfUser($u->loadUserByLogin('admin')); $n = $u->createUser($x, is_array($g) ? $g : iterator_to_array($g)); file_put_contents($a, $m === 'editor' ? (string)$n->id : json_encode(['l' => $l, 'p' => $p])); echo $m === 'editor' ? "user without rights created\n" : "administrator created\n";
    } else {
        $i = $c->loadContentInfo((int)$a);
        foreach ($groups as $g) { if (!str_ends_with($g->identifier, '_lock')) { continue; }
            if ($m === 'lock') { foreach ($s->loadObjectStates($g) as $t) { if ($t->identifier === 'locked') { $s->setContentState($i, $g, $t); } } }
            echo "  Platform, content $a: ", $g->identifier, '/', $s->getContentState($i, $g)->identifier, "\n"; }
    }
}); } catch (Throwable $e) { echo '  Platform, ', $m, ' FAILED: ', get_class($e), ': ', substr($e->getMessage(), 0, 300), "\n"; exit(1); }
