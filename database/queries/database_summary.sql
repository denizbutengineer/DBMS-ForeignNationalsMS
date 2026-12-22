-- ============================================
-- Q.13 - DATABASE SUMMARY
-- ============================================
-- Exact row counts and sizes of every FNMS table, plus object counts.
--   psql -d fnms -f database/queries/database_summary.sql

\set ON_ERROR_STOP on

SELECT
    ATable.table_schema || '.' || ATable.table_name AS Table_Name,
    (XPATH('/row/c/text()', QUERY_TO_XML(
        FORMAT('SELECT COUNT(*) AS c FROM %I.%I', ATable.table_schema, ATable.table_name),
        FALSE, TRUE, ''
    )))[1]::TEXT::BIGINT AS Row_Count,
    PG_SIZE_PRETTY(PG_TOTAL_RELATION_SIZE(FORMAT('%I.%I', ATable.table_schema, ATable.table_name)::REGCLASS)) AS Total_Size
FROM information_schema.tables AS ATable
WHERE ATable.table_schema IN ('app_internal', 'entity', 'relation')
  AND ATable.table_type = 'BASE TABLE'
ORDER BY ATable.table_schema, ATable.table_name;

SELECT
    (SELECT COUNT(*) FROM information_schema.views AS AView
      WHERE AView.table_schema = 'api_internal') AS Views,
    (SELECT COUNT(*) FROM pg_proc AS AProc
      WHERE AProc.pronamespace = 'api_internal'::REGNAMESPACE AND AProc.prokind = 'f'
        AND AProc.prorettype <> 'trigger'::REGTYPE) AS Functions,
    (SELECT COUNT(*) FROM pg_proc AS AProc
      WHERE AProc.pronamespace IN ('api_internal'::REGNAMESPACE, 'app_internal'::REGNAMESPACE)
        AND AProc.prokind = 'p') AS Procedures,
    (SELECT COUNT(*) FROM pg_trigger AS ATrigger WHERE NOT ATrigger.tgisinternal) AS Triggers,
    (SELECT COUNT(*) FROM pg_indexes AS AIndex
      WHERE AIndex.schemaname IN ('app_internal', 'entity', 'relation')) AS Indexes,
    PG_SIZE_PRETTY(PG_DATABASE_SIZE(CURRENT_DATABASE())) AS Database_Size;
