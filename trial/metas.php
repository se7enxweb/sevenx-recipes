<?php

/** Is there a description or are there keywords in the metadata of the demo's contents, and do they reach the repository? metas.php <project> */

declare(strict_types=1);

$root = $argv[1];
chdir($root);
require $root . '/vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv($root . '/.env');
$kernel = new App\Kernel((string) $_SERVER['APP_ENV'], false);
$kernel->boot();
$repository = $kernel->getContainer()->get('ezpublish.api.repository');
$repository->sudo(static function ($repository): void {
    $query = new Ibexa\Contracts\Core\Repository\Values\Content\Query(['filter' => new Ibexa\Contracts\Core\Repository\Values\Content\Query\Criterion\MatchAll(), 'limit' => 1000]);
    $fields = $values = 0;
    $identifiers = [];
    foreach ($repository->getSearchService()->findContent($query)->searchHits as $hit) {
        foreach ($hit->valueObject->getFields() as $field) {
            if ($field->fieldTypeIdentifier === 'novaseometas') {
                ++$fields;
                $identifiers[$field->fieldDefIdentifier] = true;
                $values += isset($field->value->metas) || (string) $field->value !== '' ? 1 : 0;
            }
        }
    }
    echo "metadata fields read through the repository: $fields, with a value: $values, identifiers: ", implode(', ', array_keys($identifiers)), "\n";
});
if (!str_starts_with((string) ($_ENV['DATABASE_URL'] ?? ''), 'mongodb')) {
    $pdo = new PDO('mysql:host=127.0.0.1;dbname=site;charset=utf8mb4', 'root', 'trial');
    foreach ($pdo->query("SHOW TABLES")->fetchAll(PDO::FETCH_COLUMN) as $table) {
        if (str_contains($table, 'novaseo')) {
            echo "table $table: ", $pdo->query("SELECT COUNT(*) FROM `$table`")->fetchColumn(), " rows\n";
        }
        if (in_array($table, ['ezcontentobject_attribute', 'ibexa_content_field'], true)) {
            echo "$table: ", $pdo->query("SELECT COUNT(*), SUM(LENGTH(COALESCE(data_text, '')) > 0) FROM `$table` WHERE data_type_string = 'novaseometas'")->fetch(PDO::FETCH_NUM) |> (static fn (array $r): string => "$r[0] fields, $r[1] with a stored text"), "\n";
        }
    }
}
