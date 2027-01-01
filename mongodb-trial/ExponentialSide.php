<?php

/**
 * What Exponential does in the test of a shared MongoDB, run as a process of its own in its root directory.
 *
 * Arguments: the root directory. Input: JSON with server, port, database, mount and steps. Answers after "=====".
 */
declare(strict_types=1);

chdir($argv[1]);
$input = json_decode((string)stream_get_contents(STDIN), true, 512, JSON_THROW_ON_ERROR);
require_once $argv[1] . '/autoload.php';

final class ExponentialSide
{
    private const int ADMIN = 14;

    public function __construct(private readonly array $input) {}

    /** The start data, as the setup wizard imports it */
    public function install(): array
    {
        $db = eZDB::instance();
        $schema = eZDbSchema::readArray('share/db_schema.dba');
        $data = $this->readData();
        $installer = new expMongoSchema(['instance' => $db, 'schema' => $schema, 'data' => $data]);
        if (!$installer->insertSchema(['schema' => true, 'data' => true])) {
            throw new RuntimeException('The start data were not imported');
        }
        expDFSFileHandlerMongoDBBackend::createSchema(
            new MongoDB\Driver\Manager($this->uri()),
            $this->input['database'],
            getcwd() . '/kernel/sql/mongodb/cluster_dfs_schema.json'
        );

        return ['rows' => array_sum(array_map(static fn ($table): int => count($table['rows'] ?? []), $data))];
    }

    public function addLanguage(string $code): int
    {
        $language = eZContentLanguage::fetchByLocale($code) ?: eZContentLanguage::addLanguage($code, $code);

        return (int)$language->attribute('id');
    }

    public function createClass(string $identifier, string $main): int
    {
        $class = eZContentClass::create(self::ADMIN, [
            'name' => 'Trial item', 'identifier' => $identifier, 'contentobject_name' => '<title>', 'is_container' => 1,
        ], $main);
        $class->store();
        $id = (int)$class->attribute('id');
        eZContentClassClassGroup::create($id, eZContentClass::VERSION_STATUS_DEFINED, 1, 'Content')->store();
        $attributes = [];
        $types = ['title' => 'ezstring', 'tags' => 'ezkeyword', 'related' => 'ezobjectrelationlist', 'picture' => 'ezimage'];
        foreach ($types as $name => $type) {
            $attribute = eZContentClassAttribute::create($id, $type, ['name' => ucfirst($name), 'identifier' => $name], $main);
            $attribute->setAttribute('version', $class->attribute('version'));
            $attribute->setAttribute('placement', count($attributes) + 1);
            $attribute->dataType()->initializeClassAttribute($attribute);
            $attribute->store();
            $attributes[] = $attribute;
        }
        $class->storeVersioned($attributes, eZContentClass::VERSION_STATUS_DEFINED);

        return $id;
    }

    public function create(string $class, string $code, int $parentId, array $values): int
    {
        $object = eZContentClass::fetchByIdentifier($class)->instantiateIn($code, self::ADMIN, 1);
        $id = (int)$object->attribute('id');
        $this->place($id, $this->nodeId($parentId));
        $this->write($object->version(1), $code, $values);
        $this->publish($id, 1);

        return $id;
    }

    public function draft(int $id, string $code, array $values): int
    {
        $object = $this->object($id);
        $from = in_array($code, $object->availableLanguages(), true) ? $code : $object->initialLanguageCode();
        $version = $object->createNewVersionIn($code, $from);
        $this->write($version, $code, $values);
        // The editor names the draft when it is stored
        $object = $this->object($id);
        $number = (int)$version->attribute('version');
        $object->setName($object->contentClass()->contentObjectName($object, $number, $code), $number, $code);

        return $number;
    }

    public function publish(int $id, int $version): bool
    {
        $this->newRequest();
        $result = eZOperationHandler::execute('content', 'publish', ['object_id' => $id, 'version' => $version]);
        if ((int)$this->object($id)->attribute('current_version') !== $version) {
            throw new RuntimeException("Version $version of $id was not published: " . json_encode($result));
        }

        return true;
    }

    public function edit(int $id, string $code, array $values): int
    {
        $version = $this->draft($id, $code, $values);
        $this->publish($id, $version);

        return $version;
    }

    public function read(int $id, ?int $version = null): ?array
    {
        $object = $this->object($id);
        if (!$object) {
            return null;
        }
        $node = $object->mainNode();
        $codes = $version === null ? $object->availableLanguages() : array_map(
            static fn ($translation) => $translation->attribute('language_code'),
            $object->version($version)->translations(true)
        );
        $languages = [];
        foreach ($codes as $code) {
            $map = $object->fetchDataMap($version ?? false, $code);
            $image = $map['picture']->content()->attribute('original');
            $file = is_array($image) ? (string)$image['url'] : '';
            $relations = array_column($map['related']->content()['relation_list'], 'contentobject_id');
            $tags = $map['tags']->content()->keywordArray();
            sort($tags);
            $languages[$code] = [
                'title' => $map['title']->attribute('data_text'),
                'tags' => $tags,
                'related' => array_map(intval(...), $relations),
                'picture' => $file === '' ? null : [
                    'text' => (string)$map['picture']->content()->attribute('alternative_text'),
                    'file' => is_file($file) ? sha1_file($file) : 'missing: ' . $file,
                ],
            ];
            if ($version === null) {
                // As a site in this language that shows the others where there is no translation
                $this->languages(array_values(array_unique([$code, 'eng-US', 'eng-GB', 'ger-DE'])));
                $own = eZContentObjectTreeNode::fetch($node->attribute('node_id'), $code, true);
                $languages[$code] += [
                    'name' => $object->name(false, $code),
                    'path' => $own ? strtolower(trim($own->pathWithNames(), '/')) : '',
                ];
            }
        }
        $this->languages();
        ksort($languages);

        return $version !== null ? ['languages' => $languages] : [
            'version' => (int)$object->attribute('current_version'),
            'section' => (int)$object->attribute('section_id'),
            'owner' => (int)$object->attribute('owner_id'),
            'parent' => (int)eZContentObjectTreeNode::fetch($node->attribute('parent_node_id'))->attribute('contentobject_id'),
            'languages' => $languages,
        ];
    }

    public function copy(int $id, int $parentId): int
    {
        $class = (int)$this->object($id)->attribute('contentclass_id');
        $before = $this->idsOfClass($class);
        $result = eZContentObjectTreeNodeOperations::copy($this->nodeId($id), $this->nodeId($parentId));
        $new = array_values(array_diff($this->idsOfClass($class), $before));
        if (count($new) !== 1) {
            throw new RuntimeException('The copy made ' . count($new) . ' objects: ' . json_encode($result));
        }

        return $new[0];
    }

    public function move(int $id, int $parentId): bool
    {
        $nodeId = $this->nodeId($id);

        return eZContentOperationCollection::moveNode($nodeId, $id, $this->nodeId($parentId))['status'];
    }

    public function removeTranslation(int $id, string $code): bool
    {
        return (bool)$this->object($id)->removeTranslation((int)eZContentLanguage::fetchByLocale($code)->attribute('id'));
    }

    public function remove(int $id): bool
    {
        eZContentObjectTreeNode::removeSubtrees([$this->nodeId($id)], false);

        return $this->object($id) === null;
    }

    public function createUser(string $login, string $code, string $password): int
    {
        $object = eZContentClass::fetchByIdentifier('user')->instantiateIn($code, self::ADMIN, 2);
        $id = (int)$object->attribute('id');
        $this->place($id, $this->nodeId(11));
        $type = eZUser::hashType();
        $hash = eZUser::createHash($login, $password, eZUser::site(), $type);
        foreach ($object->version(1)->contentObjectAttributes() as $attribute) {
            $name = $attribute->attribute('contentclass_attribute_identifier');
            if ($name === 'user_account') {
                $account = implode('|', [$login, $login . '@link.invalid', $hash, eZUser::passwordHashTypeName($type), 1]);
                if (!$attribute->fromString($account)) {
                    throw new RuntimeException('The account was refused');
                }
                $attribute->store();
            } elseif ($name === 'first_name' || $name === 'last_name') {
                $attribute->setAttribute('data_text', ucfirst($name));
                $attribute->store();
            }
        }
        $this->publish($id, 1);

        return $id;
    }

    public function setPassword(int $userId, string $password): bool
    {
        $user = eZUser::fetch($userId);
        $user->setInformation($userId, $user->attribute('login'), $user->attribute('email'), $password, $password);
        $user->store();

        return true;
    }

    public function checkPassword(string $login, string $password): bool
    {
        $user = eZUser::fetchByName($login);

        return $user && $user->isEnabled() && eZUser::authenticateHash(
            $login,
            $password,
            eZUser::site(),
            (int)$user->attribute('password_hash_type'),
            $user->attribute('password_hash')
        );
    }

    /** Editing content of a type in the standard section, below a place */
    public function createRole(string $name, int $classId, int $userId, int $placeId): int
    {
        $role = eZRole::create($name);
        $role->store();
        $role->appendPolicy('content', 'edit', ['Class' => [$classId], 'Section' => [1]]);
        $role->assignToUser($userId, 'subtree', $this->nodeId($placeId));
        eZRole::expireCache();

        return (int)$role->attribute('id');
    }

    public function addPolicy(int $roleId, string $module, string $function, int $sectionId): bool
    {
        eZRole::fetch($roleId)->appendPolicy($module, $function, ['Section' => [$sectionId]]);
        eZRole::expireCache();

        return true;
    }

    public function policies(int $roleId): array
    {
        $policies = [];
        foreach (eZRole::fetch($roleId)->policyList() as $policy) {
            $limitations = [];
            foreach ($policy->limitationList() as $limitation) {
                $values = array_map(strval(...), $limitation->attribute('values_as_array'));
                sort($values);
                $limitations[$limitation->attribute('identifier')] = $values;
            }
            ksort($limitations);
            $policies[] = [$policy->attribute('module_name'), $policy->attribute('function_name'), $limitations];
        }
        usort($policies, static fn ($a, $b): int => json_encode($a) <=> json_encode($b));

        return $policies;
    }

    public function canEdit(int $userId, int $id): bool
    {
        eZUser::cleanupCache();
        eZUser::setCurrentlyLoggedInUser(eZUser::fetch($userId), $userId, eZUser::NO_SESSION_REGENERATE);
        try {
            return (bool)$this->object($id)->attribute('can_edit');
        } finally {
            eZUser::setCurrentlyLoggedInUser(eZUser::fetch(self::ADMIN), self::ADMIN, eZUser::NO_SESSION_REGENERATE);
        }
    }

    public function lock(int $id, string $state): bool
    {
        foreach ($this->lockNames() as $name) {
            $group = eZContentObjectStateGroup::fetchByIdentifier($name);
            if ($group) {
                return $this->object($id)->assignState(
                    eZContentObjectState::fetchByIdentifier($state, (int)$group->attribute('id'))
                );
            }
        }
        throw new RuntimeException('Exponential finds no lock group');
    }

    /** null: Exponential knows no lock group of this object */
    public function isLocked(int $id): ?bool
    {
        $states = $this->object($id)->stateIdentifierArray();
        foreach ($this->lockNames() as $name) {
            if (in_array("$name/locked", $states, true)) {
                return true;
            }
            if (in_array("$name/not_locked", $states, true)) {
                return false;
            }
        }

        return null;
    }

    public function storeFile(string $id, string $contents): bool
    {
        $path = 'var/storage/' . $id;
        eZDir::mkdir(dirname($path), false, true);
        file_put_contents($path, $contents);

        return (bool)$this->cluster()->_store($path, 'text/plain', 'binaryfile');
    }

    public function readFile(string $id): ?array
    {
        $cluster = $this->cluster();
        $path = 'var/storage/' . $id;
        if (!$cluster->_exists($path)) {
            return null;
        }

        return ['size' => (int)$cluster->_fetchMetadata($path)['size'], 'contents' => $cluster->_fetchContents($path)];
    }

    public function deleteFile(string $id): bool
    {
        $this->cluster()->_delete('var/storage/' . $id);

        return true;
    }

    public function languages(array $codes = []): void
    {
        eZContentLanguage::setPrioritizedLanguages($codes ?: ['eng-US', 'eng-GB', 'ger-DE']);
        unset($GLOBALS['eZContentObjectDefaultLanguage']);
        $this->newRequest();
    }

    /** @return string[] the names of the lock group this version of Exponential knows */
    private function lockNames(): array
    {
        $name = 'eZContentObjectStateGroup::LOCK_IDENTIFIERS';

        return defined($name) ? constant($name) : ['ez_lock'];
    }

    private function cluster(): expDFSFileHandlerMongoDBBackend
    {
        $ini = eZINI::instance('file.ini');
        $settings = [
            'DBBackend' => 'expDFSFileHandlerMongoDBBackend', 'DBHost' => $this->uri(), 'DBPort' => '', 'DBSocket' => '',
            'DBName' => $this->input['database'], 'DBUser' => '', 'DBPassword' => '', 'MountPointPath' => $this->input['mount'],
        ];
        foreach ($settings as $name => $value) {
            $ini->setVariable('eZDFSClusteringSettings', $name, $value);
        }
        $backend = new expDFSFileHandlerMongoDBBackend();
        $backend->_connect();

        return $backend;
    }

    private function uri(): string
    {
        return sprintf('mongodb://%s:%s/', $this->input['server'], $this->input['port']);
    }

    private function readData(): array
    {
        $schema = $data = null;
        include 'share/db_data.dba';
        if (!is_array($data)) {
            throw new RuntimeException('The start data were not read');
        }

        return $data;
    }

    private function place(int $id, int $parentNodeId): void
    {
        eZNodeAssignment::create([
            'contentobject_id' => $id, 'contentobject_version' => 1, 'parent_node' => $parentNodeId, 'is_main' => 1,
        ])->store();
    }

    private function write(eZContentObjectVersion $version, string $code, array $values): void
    {
        foreach ($version->contentObjectAttributes($code) as $attribute) {
            $name = $attribute->attribute('contentclass_attribute_identifier');
            if (!array_key_exists($name, $values)) {
                continue;
            }
            $value = $values[$name];
            if ($name === 'title') {
                $attribute->setAttribute('data_text', $value);
            } else {
                $text = match ($name) {
                    'tags' => implode(', ', $value),
                    'related' => implode('-', $value),
                    'picture' => $value['path'] . '|' . $value['text'],
                };
                if ($attribute->fromString($text) === false) {
                    throw new RuntimeException("The value of $name was refused");
                }
            }
            $attribute->store();
        }
    }

    private function object(int $id): ?eZContentObject
    {
        $this->newRequest();

        return eZContentObject::fetch($id) ?: null;
    }

    private function nodeId(int $objectId): int
    {
        return (int)$this->object($objectId)->attribute('main_node_id');
    }

    /** @return int[] */
    private function idsOfClass(int $classId): array
    {
        $rows = eZDB::instance()->arrayQuery("SELECT id FROM ezcontentobject WHERE contentclass_id = $classId");

        return array_map(static fn (array $row): int => (int)$row['id'], $rows);
    }

    private function newRequest(): void
    {
        eZContentObject::clearCache();
        eZURLAliasML::$PathByActionListCache = [];
        if (class_exists('expRequestObjectCache')) {
            expRequestObjectCache::clear();
        }
        foreach (['eZContentObjectVersionCache', 'eZContentObjectContentObjectCache', 'eZContentObjectDataMapCache'] as $name) {
            unset($GLOBALS[$name]);
        }
    }
}

// The kernel would replace the message by a general one
try {
    $GLOBALS['eZCurrentAccess'] = ['name' => 'test', 'type' => 1];
    $db = new expMongoDB([
        'server' => $input['server'], 'port' => $input['port'], 'user' => '', 'password' => '', 'database' => $input['database'],
        'use_slave_server' => false, 'slave_server' => '', 'slave_port' => false, 'slave_user' => '', 'slave_password' => '',
        'slave_database' => '', 'socket' => false, 'charset' => 'utf-8', 'is_internal_charset' => true, 'builtin_encoding' => false,
        'connect_retries' => 1, 'use_persistent_connection' => false, 'show_errors' => true,
    ]);
    if (!$db->IsConnected) {
        throw new RuntimeException('Exponential has no connection to MongoDB');
    }
    $db->setErrorHandling(eZDB::ERROR_HANDLING_EXCEPTIONS);
    eZDB::setInstance($db);
    eZModule::setGlobalPathList(['kernel']);
    $side = new ExponentialSide($input);
    $answers = [];
    foreach ($input['steps'] as $step) {
        $name = array_shift($step);
        if ($name !== 'install') {
            eZContentLanguage::expireCache();
            eZUser::setCurrentlyLoggedInUser(eZUser::fetch(14), 14, eZUser::NO_SESSION_REGENERATE);
            $side->languages();
        }
        $answers[] = $side->$name(...$step);
    }
    eZContentLanguage::expireCache();
    echo "\n=====\n", json_encode($answers, JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), "\n";
} catch (Throwable $e) {
    fwrite(STDERR, $e . "\n");
    exit(1);
}
