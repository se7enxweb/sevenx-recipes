SELECT f.content_type_id, f.identifier, COUNT(*) AS number
  FROM ibexa_content_type_field_definition f
 WHERE f.status = 0
 GROUP BY f.content_type_id, f.identifier
HAVING COUNT(*) > 1
