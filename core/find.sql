SELECT t.id, t.identifier, t.status
  FROM ibexa_content_type t
 WHERE t.status <> 0
   AND NOT EXISTS (SELECT 1 FROM ibexa_content_type d WHERE d.id = t.id AND d.status = 0)
   AND EXISTS (SELECT 1 FROM ibexa_content_type_name n WHERE n.content_type_id = t.id AND n.content_type_status = 0);
