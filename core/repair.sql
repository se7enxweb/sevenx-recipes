UPDATE ibexa_content_type_field_definition SET status = 0
 WHERE status <> 0
   AND content_type_id IN (SELECT n.content_type_id FROM ibexa_content_type_name n WHERE n.content_type_status = 0)
   AND content_type_id NOT IN (SELECT id FROM (SELECT d.id FROM ibexa_content_type d WHERE d.status = 0) x);
UPDATE ibexa_content_type SET status = 0
 WHERE status <> 0
   AND id IN (SELECT n.content_type_id FROM ibexa_content_type_name n WHERE n.content_type_status = 0)
   AND id NOT IN (SELECT id FROM (SELECT d.id FROM ibexa_content_type d WHERE d.status = 0) x);
