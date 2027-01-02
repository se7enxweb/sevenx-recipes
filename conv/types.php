<?php // types.php: the names of the rich text type in a new installation, in fields and in field definitions
$d = new PDO('sqlite:' . getcwd() . '/var/data.db'); $d->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
foreach ([['ibexa_content_field', 'content_type_field_definition_id', 'ibexa_content_type_field_definition', 'content_type_id'], ['ezcontentobject_attribute', 'contentclassattribute_id', 'ezcontentclass_attribute', 'contentclass_id']] as [$f, $r, $c, $k]) {
    if (!$d->query("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = '$f'")->fetchColumn()) { continue; }
    foreach ($d->query("SELECT data_type_string, count(*) FROM $c WHERE data_type_string LIKE '%richtext%' OR data_type_string = 'ezxmltext' GROUP BY 1")->fetchAll(PDO::FETCH_NUM) as $x) { echo "  definitions, $x[0]: $x[1]\n"; }
    foreach ($d->query("SELECT a.data_type_string, d.data_type_string, d.$k, d.identifier, count(*), sum(CASE WHEN a.data_text IS NULL OR a.data_text = '' THEN 1 ELSE 0 END) FROM $f a LEFT JOIN $c d ON d.id = a.$r AND d." . ($f === 'ibexa_content_field' ? 'status' : 'version') . " = 0 WHERE a.data_type_string LIKE '%richtext%' OR a.data_type_string = 'ezxmltext' GROUP BY 1, 2, 3, 4")->fetchAll(PDO::FETCH_NUM) as $x) { echo "  fields, $x[0]: $x[4] of type $x[2], field $x[3], definition $x[1], without text $x[5]\n"; }
}
