<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial;

use Closure;
use DateTime;
use Ibexa\Contracts\Core\IO\BinaryFileCreateStruct;
use Ibexa\Contracts\Core\Repository\ContentService;
use Ibexa\Contracts\Core\Repository\ContentTypeService;
use Ibexa\Contracts\Core\Repository\Exceptions\NotFoundException;
use Ibexa\Contracts\Core\Repository\LanguageService;
use Ibexa\Contracts\Core\Repository\LocationService;
use Ibexa\Contracts\Core\Repository\ObjectStateService;
use Ibexa\Contracts\Core\Repository\PermissionResolver;
use Ibexa\Contracts\Core\Repository\RoleService;
use Ibexa\Contracts\Core\Repository\URLAliasService;
use Ibexa\Contracts\Core\Repository\UserService;
use Ibexa\Contracts\Core\Repository\Values\Content\Language;
use Ibexa\Contracts\Core\Repository\Values\Content\Location;
use Ibexa\Contracts\Core\Repository\Values\ObjectState\ObjectStateGroup;
use Ibexa\Contracts\Core\Repository\Values\User\Limitation\ContentTypeLimitation;
use Ibexa\Contracts\Core\Repository\Values\User\Limitation\SectionLimitation;
use Ibexa\Contracts\Core\Repository\Values\User\Limitation\SubtreeLimitation;
use Ibexa\Core\FieldType\Image;
use Ibexa\Core\FieldType\Keyword;
use Ibexa\Core\FieldType\RelationList;
use Ibexa\Core\IO\Exception\BinaryFileNotFoundException;
use Ibexa\Core\IO\IOMetadataHandler\MongoDbCluster;
use Ibexa\Core\IO\UrlDecorator;
use Ibexa\Core\Repository\Values\User\UserReference;
use Ibexa\DoctrineSchema\MongoDb\Connection;
use RuntimeException;

/**
 * The same methods as in ExponentialSide.php, with the public API of the platform. Every call gets a fresh kernel.
 */
final readonly class PlatformCalls
{
    public const string NAME = 'Platform';

    private const int ADMIN = 14;
    private const array FIELDS = [
        'title' => 'ibexa_string',
        'tags' => 'ibexa_keyword',
        'related' => 'ibexa_object_relation_list',
        'picture' => 'ibexa_image',
    ];

    /**
     * @param Closure(): (Closure(class-string): object) $restart starts the kernel again, and gives its services
     */
    public function __construct(
        private Closure $restart,
        private Connection $connection,
        private string $directory,
        private string $mount
    ) {}

    public function addLanguage(string $code): int
    {
        $service = $this->request()(LanguageService::class);
        foreach ($service->loadLanguages() as $language) {
            if ($language->languageCode === $code) {
                return $language->id;
            }
        }
        $create = $service->newLanguageCreateStruct();
        $create->languageCode = $create->name = $code;

        return $service->createLanguage($create)->id;
    }

    public function createClass(string $identifier, string $main): int
    {
        $service = $this->request()(ContentTypeService::class);
        $create = $service->newContentTypeCreateStruct($identifier);
        $create->mainLanguageCode = $main;
        $create->names = [$main => 'Trial item'];
        $create->nameSchema = '<title>';
        $create->isContainer = true;
        $position = 0;
        foreach (self::FIELDS as $name => $type) {
            $field = $service->newFieldDefinitionCreateStruct($name, $type);
            $field->names = [$main => ucfirst($name)];
            $field->position = ++$position;
            $field->isTranslatable = true;
            $create->addFieldDefinition($field);
        }
        $draft = $service->createContentType($create, [$service->loadContentTypeGroupByIdentifier('Content')]);
        $service->publishContentTypeDraft($draft);

        return $service->loadContentTypeByIdentifier($identifier)->id;
    }

    public function create(string $class, string $code, int $parentId, array $values): int
    {
        $get = $this->request();
        $content = $get(ContentService::class);
        $create = $content->newContentCreateStruct($get(ContentTypeService::class)->loadContentTypeByIdentifier($class), $code);
        foreach ($values as $name => $value) {
            $create->setField($name, $this->toValue($name, $value));
        }
        $place = $get(LocationService::class)->newLocationCreateStruct($this->getLocation($get, $parentId)->id);

        return $content->publishVersion($content->createContent($create, [$place])->getVersionInfo())->id;
    }

    public function draft(int $id, string $code, array $values): int
    {
        $content = $this->request()(ContentService::class);
        $draft = $content->createContentDraft($content->loadContentInfo($id));
        $update = $content->newContentUpdateStruct();
        $update->initialLanguageCode = $code;
        foreach ($values as $name => $value) {
            $update->setField($name, $this->toValue($name, $value), $code);
        }

        return $content->updateContent($draft->getVersionInfo(), $update)->getVersionInfo()->versionNo;
    }

    public function publish(int $id, int $version): bool
    {
        $content = $this->request()(ContentService::class);
        $content->publishVersion($content->loadVersionInfoById($id, $version));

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
        $get = $this->request();
        try {
            $content = $get(ContentService::class)->loadContent($id, Language::ALL, $version);
        } catch (NotFoundException) {
            return null;
        }
        $info = $content->contentInfo;
        $location = $this->getLocation($get, $id);
        $languages = [];
        foreach ($content->getVersionInfo()->languageCodes as $code) {
            $tags = $content->getFieldValue('tags', $code)->values;
            sort($tags);
            $picture = $content->getFieldValue('picture', $code);
            // The address a page shows, below the directory both serve
            $file = $this->directory . '/' . ltrim((string)$picture->uri, '/');
            $languages[$code] = [
                'title' => $content->getFieldValue('title', $code)->text,
                'tags' => $tags,
                'related' => array_map(intval(...), $content->getFieldValue('related', $code)->destinationContentIds),
                'picture' => (string)$picture->id === '' ? null : [
                    'text' => (string)$picture->alternativeText,
                    'file' => is_file($file) ? sha1_file($file) : 'missing: ' . $file,
                ],
            ];
            if ($version === null) {
                $languages[$code] += [
                    'name' => $content->getName($code),
                    'path' => strtolower(trim($get(URLAliasService::class)->reverseLookup($location, $code)->path, '/')),
                ];
            }
        }
        ksort($languages);

        return $version !== null ? ['languages' => $languages] : [
            'version' => $info->currentVersionNo,
            'section' => $info->getSectionId(),
            'owner' => $info->ownerId,
            'parent' => $get(LocationService::class)->loadLocation($location->parentLocationId)->contentId,
            'languages' => $languages,
        ];
    }

    public function copy(int $id, int $parentId): int
    {
        $get = $this->request();
        $content = $get(ContentService::class);
        $place = $get(LocationService::class)->newLocationCreateStruct($this->getLocation($get, $parentId)->id);

        return $content->copyContent($content->loadContentInfo($id), $place)->id;
    }

    public function move(int $id, int $parentId): bool
    {
        $get = $this->request();
        $get(LocationService::class)->moveSubtree($this->getLocation($get, $id), $this->getLocation($get, $parentId));

        return true;
    }

    public function removeTranslation(int $id, string $code): bool
    {
        $content = $this->request()(ContentService::class);
        $content->deleteTranslation($content->loadContentInfo($id), $code);

        return true;
    }

    public function remove(int $id): bool
    {
        $content = $this->request()(ContentService::class);
        $content->deleteContent($content->loadContentInfo($id));

        return true;
    }

    public function createUser(string $login, string $code, string $password): int
    {
        $service = $this->request()(UserService::class);
        $create = $service->newUserCreateStruct($login, $login . '@link.invalid', $password, $code);
        $create->setField('first_name', 'First_name');
        $create->setField('last_name', 'Last_name');

        return $service->createUser($create, [$service->loadUserGroup(11)])->id;
    }

    public function setPassword(int $userId, string $password): bool
    {
        $service = $this->request()(UserService::class);
        $service->updateUserPassword($service->loadUser($userId), $password);

        return true;
    }

    public function checkPassword(string $login, string $password): bool
    {
        $service = $this->request()(UserService::class);
        $user = $service->loadUserByLogin($login);

        return $user->enabled && $service->checkUserCredentials($user, $password);
    }

    public function createRole(string $name, int $classId, int $userId, int $placeId): int
    {
        $get = $this->request();
        $service = $get(RoleService::class);
        $policy = $service->newPolicyCreateStruct('content', 'edit');
        $policy->addLimitation(new ContentTypeLimitation(['limitationValues' => [$classId]]));
        $policy->addLimitation(new SectionLimitation(['limitationValues' => [1]]));
        $create = $service->newRoleCreateStruct($name);
        $create->addPolicy($policy);
        $service->publishRoleDraft($service->createRole($create));
        $role = $service->loadRoleByIdentifier($name);
        $service->assignRoleToUser($role, $get(UserService::class)->loadUser($userId), new SubtreeLimitation([
            'limitationValues' => [$this->getLocation($get, $placeId)->pathString],
        ]));

        return $role->id;
    }

    public function addPolicy(int $roleId, string $module, string $function, int $sectionId): bool
    {
        $service = $this->request()(RoleService::class);
        $policy = $service->newPolicyCreateStruct($module, $function);
        $policy->addLimitation(new SectionLimitation(['limitationValues' => [$sectionId]]));
        $draft = $service->createRoleDraft($service->loadRole($roleId));
        $service->publishRoleDraft($service->addPolicyByRoleDraft($draft, $policy));

        return true;
    }

    public function policies(int $roleId): array
    {
        $policies = [];
        foreach ($this->request()(RoleService::class)->loadRole($roleId)->getPolicies() as $policy) {
            $limitations = [];
            foreach ($policy->getLimitations() as $limitation) {
                $values = array_map(strval(...), $limitation->limitationValues);
                sort($values);
                $limitations[$limitation->getIdentifier()] = $values;
            }
            ksort($limitations);
            $policies[] = [$policy->module, $policy->function, $limitations];
        }
        usort($policies, static fn ($a, $b): int => json_encode($a) <=> json_encode($b));

        return $policies;
    }

    public function canEdit(int $userId, int $id): bool
    {
        $get = $this->request();
        $info = $get(ContentService::class)->loadContentInfo($id);
        $permissions = $get(PermissionResolver::class);
        $permissions->setCurrentUserReference(new UserReference($userId));

        return $permissions->canUser('content', 'edit', $info);
    }

    public function lock(int $id, string $state): bool
    {
        $get = $this->request();
        $service = $get(ObjectStateService::class);
        $group = $this->getLockGroup($service);
        $service->setContentState(
            $get(ContentService::class)->loadContentInfo($id),
            $group,
            $service->loadObjectStateByIdentifier($group, $state)
        );

        return true;
    }

    public function isLocked(int $id): ?bool
    {
        $get = $this->request();
        $service = $get(ObjectStateService::class);
        $info = $get(ContentService::class)->loadContentInfo($id);

        return $service->getContentState($info, $this->getLockGroup($service))->identifier === 'locked';
    }

    public function storeFile(string $id, string $contents): bool
    {
        $path = $this->mount . '/var/storage/' . $id;
        if (!is_dir(dirname($path))) {
            mkdir(dirname($path), 0777, true);
        }
        file_put_contents($path, $contents);
        $file = new BinaryFileCreateStruct();
        $file->id = $id;
        $file->mimeType = 'text/plain';
        $file->size = strlen($contents);
        $file->mtime = new DateTime();
        $this->getCluster()->create($file);

        return true;
    }

    public function readFile(string $id): ?array
    {
        $cluster = $this->getCluster();
        if (!$cluster->exists($id)) {
            return null;
        }

        return [
            'size' => $cluster->load($id)->size,
            'contents' => file_get_contents($this->mount . '/var/storage/' . $id),
        ];
    }

    public function deleteFile(string $id): bool
    {
        try {
            $this->getCluster()->delete($id);
        } catch (BinaryFileNotFoundException) {
            return false;
        }

        return true;
    }

    /**
     * @return Closure(class-string): object
     */
    private function request(): Closure
    {
        $get = ($this->restart)();
        $get(PermissionResolver::class)->setCurrentUserReference(new UserReference(self::ADMIN));

        return $get;
    }

    private function getLocation(Closure $get, int $contentId): Location
    {
        $info = $get(ContentService::class)->loadContentInfo($contentId);

        return $get(LocationService::class)->loadLocation((int)$info->mainLocationId);
    }

    private function getLockGroup(ObjectStateService $service): ObjectStateGroup
    {
        foreach ($service->loadObjectStateGroups() as $group) {
            if (in_array($group->identifier, ['ibexa_lock', 'ez_lock'], true)) {
                return $group;
            }
        }
        throw new RuntimeException('The platform finds no lock group');
    }

    private function getCluster(): MongoDbCluster
    {
        return new MongoDbCluster($this->connection, new class() implements UrlDecorator {
            public function decorate(string $id): string
            {
                return 'var/storage/' . $id;
            }

            public function undecorate(string $url): string
            {
                return substr($url, strlen('var/storage/'));
            }
        });
    }

    private function toValue(string $name, mixed $value): mixed
    {
        return match ($name) {
            'tags' => new Keyword\Value($value),
            'related' => new RelationList\Value($value),
            'picture' => new Image\Value([
                'inputUri' => $value['path'],
                'fileName' => basename($value['path']),
                'fileSize' => filesize($value['path']),
                'alternativeText' => $value['text'],
            ]),
            default => $value,
        };
    }
}
