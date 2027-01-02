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
    // from the data: a group that may edit content, without all rights and without the administration's modules; the fewest rights first
    $found = [];
    foreach ($groups as $label => $group) {
        $policies = [];
        foreach ($repository->getRoleService()->getRoleAssignmentsForUserGroup($group) as $assignment) {
            foreach ($assignment->getRole()->getPolicies() as $policy) {
                $policies[] = $policy->module . '/' . $policy->function;
            }
        }
        echo "group $label: ", count($policies), " policies\n";
        if (!in_array('*/*', $policies, true) && array_intersect(['content/edit', 'content/*'], $policies) && !array_intersect(['role/*', 'setup/*', 'setup/administrate'], $policies)) {
            $found[$label] = count($policies);
        }
    }
    if ($found === []) {
        throw new RuntimeException('WRONG: no group that may edit content without all rights');
    }
    asort($found);
    $name = array_key_first($found);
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
    // and two an editor made for an article of the first site
    $article = $repository->getLocationService()->loadLocation(177);
    $aliases->createUrlAlias($article, '/trialoffer', 'eng-GB', false, true);
    $aliases->createUrlAlias($article, '/trialoffermoved', 'eng-GB', true, true);
    $repository->getURLWildcardService()->create('trialwild/*', 'trialmodule/{1}', false);
    $repository->getURLWildcardService()->create('trialwildmoved/*', 'trialmodule/{1}', true);
    echo "editor in the group $name, roles: ", implode(', ', $roles), "\n";
});
