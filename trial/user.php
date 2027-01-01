<?php // creates an administrator with a random password in this test installation and writes both to the file $argv[1]; prints nothing of it
require getcwd() . '/vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv(getcwd() . '/.env');
$l = 'assets-check-' . bin2hex(random_bytes(4)); $p = 'Aa1!' . bin2hex(random_bytes(12)); $k = new App\Kernel($_SERVER['APP_ENV'], false); $k->boot();
($k->getContainer()->has('ezpublish.api.repository') ? $k->getContainer()->get('ezpublish.api.repository') : $k->getContainer()->get('ibexa.api.repository'))->sudo(static function ($r) use ($l, $p): void {
    $u = $r->getUserService(); $s = $u->newUserCreateStruct($l, $l . '@example.com', $p, 'eng-GB'); $s->setField('first_name', 'Assets'); $s->setField('last_name', 'Check');
    $g = $u->loadUserGroupsOfUser($u->loadUserByLogin('admin')); $u->createUser($s, is_array($g) ? $g : iterator_to_array($g));
});
file_put_contents($argv[1], json_encode(['l' => $l, 'p' => $p])); echo "administrator created\n";
