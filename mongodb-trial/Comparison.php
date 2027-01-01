<?php

declare(strict_types=1);

namespace Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial;

use MongoDB\Driver\Command;
use MongoDB\Driver\Manager;
use MongoDB\Driver\Query;

/**
 * Compares every stored document before and after a step, with the types MongoDB has for the values.
 */
final class Comparison
{
    /** What a step may always change: counters, the words of the search, caches and notes */
    private const string FREE = '/^(ezsequence|ezsearch_.*|ibexa_.*|ezsession|ezpending_actions|ezsite_data|ezcontentbrowserecent|ezpreferences|ezuservisit)$/';

    /** Where Exponential writes down what was done. Documents may be added; those that are there may not change */
    private const string LOGS = '/^(expuser_session|expuser_audit|eznotificationevent)$/';

    /** What belongs to a role and its policies */
    public const string ROLES = '/^(ezrole|ezpolicy|ezpolicy_limitation|ezpolicy_limitation_value|ezuser_role)$/';

    public const string TYPES = '/^(ezcontentclass.*|ezcontent_language)$/';

    public const string FILES = '/^ezdfsfile/';

    /** @var array<string, array<string, array<string, array<string, string>>>> collection => field => writer => type => an example */
    private array $types = [];

    /**
     * @return array<string, array<string, array<string, mixed>>> collection => key => field => value in extended JSON
     */
    public static function read(Manager $manager, string $database): array
    {
        $stored = [];
        foreach ($manager->executeCommand($database, new Command(['listCollections' => 1, 'nameOnly' => true])) as $collection) {
            $name = $collection->name;
            if (str_starts_with($name, 'system.')) {
                continue;
            }
            $key = [];
            foreach ($manager->executeCommand($database, new Command(['listIndexes' => $name])) as $index) {
                if ($index->name === 'PRIMARY') {
                    $key = array_keys((array)$index->key);
                }
            }
            $cursor = $manager->executeQuery("$database.$name", new Query([], ['sort' => ['_id' => 1]]));
            $cursor->setTypeMap(['root' => 'bson']);
            $stored[$name] = [];
            foreach ($cursor as $document) {
                $fields = self::joinIntegers(json_decode($document->toCanonicalExtendedJSON(), true, 512, JSON_THROW_ON_ERROR));
                $stored[$name][self::keyOf($fields, $key, $stored[$name])] = $fields;
            }
            ksort($stored[$name]);
        }
        ksort($stored);

        return $stored;
    }

    /**
     * @param int[] $owners the content the step changes
     * @param string $allowed pattern of collections the step may change besides those of the content
     *
     * @return array{compared: int, same: int, changed: int, added: int, removed: int, faults: string[]}
     */
    public function compare(string $writer, array $before, array $after, array $owners, string $allowed = '/^$/'): array
    {
        $result = ['compared' => 0, 'same' => 0, 'changed' => 0, 'added' => 0, 'removed' => 0, 'faults' => []];
        $map = self::getMap($before, $after);
        foreach (array_unique([...array_keys($before), ...array_keys($after)]) as $collection) {
            $old = $before[$collection] ?? [];
            $new = $after[$collection] ?? [];
            $isFree = preg_match(self::FREE, $collection) === 1 || preg_match($allowed, $collection) === 1;
            foreach ($old as $key => $fields) {
                ++$result['compared'];
                $now = $new[$key] ?? null;
                $owner = self::ownerOf($collection, $fields, $map);
                $mayChange = $isFree || in_array($owner, $owners, true);
                if ($now === null) {
                    ++$result['removed'];
                    if (!$mayChange) {
                        $result['faults'][] = "$collection $key: removed, and belongs to " . self::name($owner);
                    }
                    continue;
                }
                $changed = self::getChangedFields($fields, $now);
                if ($changed === []) {
                    ++$result['same'];
                    continue;
                }
                ++$result['changed'];
                // The time of the last change below a place goes up to the root
                $isAncestor = $collection === 'ezcontentobject_tree' && $changed === ['modified_subnode'];
                if (!$mayChange && !$isAncestor) {
                    $result['faults'][] = "$collection $key: changed, and belongs to " . self::name($owner) . ': '
                        . self::show($changed, $fields, $now);
                }
                foreach ($changed as $field) {
                    if (!array_key_exists($field, $now)) {
                        $result['faults'][] = "$collection $key: the field $field is lost, was " . json_encode($fields[$field]);
                    } elseif (array_key_exists($field, $fields)) {
                        $types = [self::typeOf($fields[$field]), self::typeOf($now[$field])];
                        if ($types[0] !== $types[1] && !in_array('null', $types, true)) {
                            $result['faults'][] = "$collection $key: $field was $types[0] and is $types[1]: "
                                . json_encode([$fields[$field], $now[$field]]);
                        }
                    }
                    if (array_key_exists($field, $now)) {
                        $this->note($writer, $collection, $field, $now[$field], (string)$key);
                    }
                }
            }
            foreach (array_diff_key($new, $old) as $key => $fields) {
                ++$result['added'];
                $owner = self::ownerOf($collection, $fields, $map);
                if (!$isFree && preg_match(self::LOGS, $collection) !== 1 && !in_array($owner, $owners, true)) {
                    $result['faults'][] = "$collection $key: added, and belongs to " . self::name($owner);
                }
                foreach ($fields as $field => $value) {
                    $this->note($writer, $collection, $field, $value, (string)$key);
                }
            }
        }
        foreach ($before['ezsequence'] ?? [] as $key => $fields) {
            $old = (int)current((array)($fields['seq'] ?? 0));
            $new = (int)current((array)($after['ezsequence'][$key]['seq'] ?? 0));
            if ($new < $old) {
                $result['faults'][] = "ezsequence $key: went from $old to $new";
            }
        }

        return $result;
    }

    /**
     * Types only one of two writers uses for a field that both write.
     *
     * @return array{conflicts: string[], notes: string[], fields: int} how many fields both have written
     */
    public function compareWriters(string $first, string $second): array
    {
        $result = ['conflicts' => [], 'notes' => [], 'fields' => 0];
        foreach ($this->types as $collection => $fields) {
            $writers = array_keys(array_merge(...array_values($fields)));
            if (!in_array($first, $writers, true) || !in_array($second, $writers, true)) {
                continue;
            }
            foreach ($fields as $field => $types) {
                $a = $types[$first] ?? [];
                $b = $types[$second] ?? [];
                if ($a === [] || $b === []) {
                    $result['notes'][] = "$collection.$field: written by " . ($a === [] ? $second : $first) . ' only, '
                        . json_encode($a + $b);
                    continue;
                }
                ++$result['fields'];
                if (array_diff_key($a, $b) === [] && array_diff_key($b, $a) === []) {
                    continue;
                }
                $line = "$collection.$field: $first " . json_encode($a) . ", $second " . json_encode($b);
                $onlyValues = static fn (array $of): array => array_diff(array_keys($of), ['null']);
                $isConflict = array_diff($onlyValues($a), $onlyValues($b)) !== []
                    && array_diff($onlyValues($b), $onlyValues($a)) !== [];
                $result[$isConflict ? 'conflicts' : 'notes'][] = $line;
            }
        }

        return $result;
    }

    /**
     * Documents of removed content.
     *
     * @return string[]
     */
    public static function findOwned(array $stored, array $map, int $owner): array
    {
        $found = [];
        foreach ($stored as $collection => $documents) {
            foreach ($documents as $key => $fields) {
                if (self::ownerOf($collection, $fields, $map) === $owner) {
                    $found[] = "$collection $key";
                }
            }
        }

        return $found;
    }

    /**
     * @return array{nodes: array<int, int>, fields: array<int, int>} content by location and by field
     */
    public static function getMap(array ...$states): array
    {
        $map = ['nodes' => [], 'fields' => []];
        foreach ($states as $stored) {
            foreach ($stored['ezcontentobject_tree'] ?? [] as $row) {
                $map['nodes'][self::number($row['node_id'] ?? 0)] = self::number($row['contentobject_id'] ?? 0);
            }
            foreach ($stored['ezcontentobject_attribute'] ?? [] as $row) {
                $map['fields'][self::number($row['id'] ?? 0)] = self::number($row['contentobject_id'] ?? 0);
            }
        }

        return $map;
    }

    /**
     * Integers of 32 and 64 bits are one type: every query and both systems treat them alike.
     */
    public static function joinIntegers(mixed $value): mixed
    {
        if (!is_array($value)) {
            return $value;
        }
        if (isset($value['$numberInt']) || isset($value['$numberLong'])) {
            return ['$integer' => current($value)];
        }

        return array_map(self::joinIntegers(...), $value);
    }

    private static function ownerOf(string $collection, array $fields, array $map): ?int
    {
        if ($collection === 'ezcontentobject') {
            return self::number($fields['id'] ?? 0);
        }
        if ($collection === 'ezurlalias_ml') {
            return preg_match('/^eznode:(\d+)$/', (string)($fields['action'] ?? ''), $match) === 1
                ? $map['nodes'][(int)$match[1]] ?? null
                : null;
        }
        foreach (['contentobject_attribute_id', 'objectattribute_id'] as $name) {
            if (isset($fields[$name]) && !isset($fields['contentobject_id'])) {
                return $map['fields'][self::number($fields[$name])] ?? null;
            }
        }
        foreach (['contentobject_id', 'from_contentobject_id', 'user_id'] as $name) {
            if (isset($fields[$name]) && $collection !== 'ezuser_role') {
                return self::number($fields[$name]);
            }
        }

        return null;
    }

    private static function keyOf(array $fields, array $key, array $taken): string
    {
        // The platform adds the index PRIMARY to the collection of the files, the key is the same without it
        $key = $key ?: [isset($fields['id']) ? 'id' : (isset($fields['name_hash']) ? 'name_hash' : '_id')];
        $values = [];
        foreach ($key as $name) {
            $value = $fields[$name] ?? null;
            $values[] = $name . '=' . (is_array($value) ? implode(',', array_map(strval(...), array_filter($value, is_scalar(...)))) : $value);
        }
        $text = implode(' ', $values);
        for ($number = 2, $unique = $text; isset($taken[$unique]); ++$number) {
            $unique = "$text #$number";
        }

        return $unique;
    }

    /**
     * @return string[] without _id: a row that is written again has a new one
     */
    private static function getChangedFields(array $old, array $new): array
    {
        $changed = [];
        foreach (array_unique([...array_keys($old), ...array_keys($new)]) as $field) {
            if ($field !== '_id' && (array_key_exists($field, $old) !== array_key_exists($field, $new) || ($old[$field] ?? null) !== ($new[$field] ?? null))) {
                $changed[] = $field;
            }
        }

        return $changed;
    }

    private function note(string $writer, string $collection, string $field, mixed $value, string $key): void
    {
        $this->types[$collection][$field][$writer][self::typeOf($value)] ??= $key;
    }

    private static function typeOf(mixed $value): string
    {
        return match (true) {
            $value === null => 'null',
            is_string($value) => 'string',
            is_bool($value) => 'bool',
            array_is_list($value) => 'array',
            str_starts_with((string)array_key_first($value), '$') => ltrim((string)array_key_first($value), '$'),
            default => 'document',
        };
    }

    private static function number(mixed $value): int
    {
        return (int)(is_array($value) ? current($value) : $value);
    }

    private static function name(?int $owner): string
    {
        return $owner === null ? 'nothing of the step' : "content $owner";
    }

    private static function show(array $changed, array $old, array $new): string
    {
        $parts = [];
        foreach ($changed as $field) {
            $parts[] = $field . ' ' . json_encode($old[$field] ?? '(none)') . ' -> ' . json_encode($new[$field] ?? '(none)');
        }

        return implode('; ', $parts);
    }
}
