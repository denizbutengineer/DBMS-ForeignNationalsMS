SELECT current_database() AS database_name, CURRENT_TIMESTAMP AS checked_at,
       current_setting('server_version') AS postgres_version;

WITH AExpected(group_name, table_name, trigger_name, function_signature) AS (
    VALUES
    ('T.0', 'relation.categorized', 'trg_validate_permit_category', 'api_internal.t_validate_permit_category()'),
    ('T.0', 'entity.visas_and_permits', 'trg_validate_permit_dates', 'api_internal.t_validate_permit_dates()'),
    ('T.0', 'entity.permit_types', 'trg_validate_permit_type_limit', 'api_internal.t_validate_permit_type_limit()'),
    ('T.1', 'relation.used_in_travel', 'trg_validate_travel_document_ownership', 'api_internal.t_validate_travel_document_ownership()'),
    ('T.1', 'relation.has_travel_document', 'trg_protect_document_relationships', 'api_internal.t_protect_document_relationships()'),
    ('T.1', 'relation.has_travel_record', 'trg_protect_travel_record_relationships', 'api_internal.t_protect_travel_record_relationships()'),
    ('T.2', 'relation.records_exit', 'trg_validate_border_exit', 'api_internal.t_validate_border_exit()'),
    ('T.2', 'relation.records_entry', 'trg_protect_official_entry', 'api_internal.t_protect_official_entry()'),
    ('T.2', 'relation.records_entry', 'trg_validate_border_entry', 'api_internal.t_validate_border_entry()')
)
SELECT AExpected.group_name,
       AExpected.table_name,
       AExpected.trigger_name,
       CASE WHEN ATrigger.oid IS NULL THEN 'MISSING'
            WHEN ATrigger.tgenabled NOT IN ('O','A') THEN 'DISABLED'
            ELSE 'PRESENT' END AS trigger_status,
       CASE WHEN to_regprocedure(AExpected.function_signature) IS NULL
            THEN 'MISSING' ELSE 'PRESENT' END AS function_status
FROM AExpected
LEFT JOIN pg_trigger AS ATrigger
    ON ATrigger.tgrelid = to_regclass(AExpected.table_name)
   AND ATrigger.tgname = AExpected.trigger_name
   AND NOT ATrigger.tgisinternal
ORDER BY AExpected.group_name, AExpected.trigger_name;

WITH AExpected(table_name) AS (
    VALUES ('entity.residencies'),
           ('relation.has_travel_document'), ('relation.has_travel_record'),
           ('relation.has_visa_or_permit'), ('relation.subjected_to'),
           ('relation.updates')
)
SELECT AExpected.table_name,
       CASE WHEN AFK.oid IS NULL THEN 'MISSING FK'
            WHEN AFK.confdeltype = 'c' THEN 'ON DELETE CASCADE'
            WHEN AFK.confdeltype = 'r' THEN 'ON DELETE RESTRICT'
            WHEN AFK.confdeltype = 'n' THEN 'ON DELETE SET NULL'
            WHEN AFK.confdeltype = 'd' THEN 'ON DELETE SET DEFAULT'
            ELSE 'NO ACTION' END AS delete_behavior
FROM AExpected
LEFT JOIN LATERAL (
    SELECT AConstraint.oid, AConstraint.confdeltype
    FROM pg_constraint AS AConstraint
    WHERE AConstraint.contype = 'f'
      AND AConstraint.conrelid = to_regclass(AExpected.table_name)
      AND AConstraint.confrelid = to_regclass('entity.foreigners')
    LIMIT 1
) AS AFK ON TRUE
ORDER BY AExpected.table_name;

SELECT 'entity.foreigner_extra_information' AS table_name,
       CASE WHEN to_regclass('entity.foreigner_extra_information') IS NULL
            THEN 'MISSING' ELSE 'PRESENT' END AS status;

SELECT ATable.relname AS table_name,
       AColumn.attname AS column_name,
       CASE WHEN AColumn.attnotnull THEN 'NOT NULL' ELSE 'NULLABLE' END AS nullability
FROM pg_attribute AS AColumn
JOIN pg_class AS ATable ON ATable.oid = AColumn.attrelid
JOIN pg_namespace AS ASchema ON ASchema.oid = ATable.relnamespace
WHERE (ASchema.nspname, ATable.relname, AColumn.attname) IN (
    ('entity','travel_documents','issued_country'),
    ('entity','travel_records','entered_border_line'),
    ('entity','visas_and_permits','valid_until'),
    ('entity','visas_and_permits','permit_status'),
    ('entity','permit_types','max_allowed_days')
)
AND NOT AColumn.attisdropped
ORDER BY table_name, column_name;
