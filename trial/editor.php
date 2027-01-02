<?php

/** Creates the account of an editor without further rights: editor.php <project> <password> */

declare(strict_types=1);

use Ibexa\Contracts\Core\Repository\Repository;

[, $root, $password] = $argv;
chdir($root);
require $root . '/vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv($root . '/.env');
$kernel = new App\Kernel((string) $_SERVER['APP_ENV'], false);
$kernel->boot();
$repository = $kernel->getContainer()->get('ezpublish.api.repository');
$repository->sudo(static function (Repository $repository) use ($password): void {
    $users = $repository->getUserService();
    $groups = [];
    $collect = static function ($parent) use (&$collect, &$groups, $users): void {
        foreach ($users->loadSubUserGroups($parent, 0, 100) as $group) {
            $groups[$group->getName()] = $group;
            $collect($group);
        }
    };
    $rootLocation = $repository->getLocationService()->loadLocation(5);
    $collect($users->loadUserGroup($rootLocation->contentId));
    echo 'groups: ', implode(', ', array_keys($groups)), "\n";
    $name = current(array_filter(array_keys($groups), static fn (string $name): bool => str_starts_with($name, 'Editor')));
    if ($name === false) {
        throw new RuntimeException('WRONG: no group of editors');
    }
    $struct = $users->newUserCreateStruct('trialeditor', 'trialeditor@example.com', $password, 'eng-GB');
    foreach ($struct->contentType->getFieldDefinitions() as $definition) {
        if ($definition->isRequired && $definition->fieldTypeIdentifier === 'ibexa_string') {
            $struct->setField($definition->identifier, 'Trial');
        }
    }
    $user = $users->createUser($struct, [$groups[$name]]);
    $roles = [];
    foreach ($repository->getRoleService()->getRoleAssignmentsForUser($user, true) as $assignment) {
        $roles[] = $assignment->getRole()->identifier;
    }
    // addresses Exponential translates itself, and that begin with a word that is no module
    $aliases = $repository->getURLAliasService();
    $aliases->createGlobalUrlAlias('module:trialmodule/hello', '/trialword/forward', 'eng-GB', false, true);
    $aliases->createGlobalUrlAlias('module:trialmodule/hello', '/trialword/moved', 'eng-GB', true, true);
    $repository->getURLWildcardService()->create('trialwild/*', 'trialmodule/{1}', false);
    $repository->getURLWildcardService()->create('trialwildmoved/*', 'trialmodule/{1}', true);
    echo "editor in the group $name, roles: ", implode(', ', $roles), "\n";
});
