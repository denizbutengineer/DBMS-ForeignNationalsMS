-- ============================================
-- I - DATABASE INITIALIZATION
-- ============================================
-- Usage (from any folder):
--   psql -d fnms -f database/initialization/init_database.sql
-- Options:
--   -v reset=true   drop all FNMS schemas first (DESTRUCTIVE)
--   -v seed=false   skip the 5000-person seed
-- Without reset, run it only on an empty database.

\set ON_ERROR_STOP on
-- Seed contains non-Latin names; Windows psql defaults to WIN1252
\encoding UTF8
\set QUIET on
SET client_min_messages = warning;

\if :{?reset}
\else
    \set reset false
\endif

\if :{?seed}
\else
    \set seed true
\endif



-- ============================================
-- I.0 - OPTIONAL RESET
-- ============================================

\if :reset
    \echo '[I.0] Dropping FNMS schemas...'
    DROP SCHEMA IF EXISTS API_INTERNAL CASCADE;
    DROP SCHEMA IF EXISTS RELATION CASCADE;
    DROP SCHEMA IF EXISTS ENTITY CASCADE;
    DROP SCHEMA IF EXISTS APP_INTERNAL CASCADE;
\endif



-- ============================================
-- I.1 - SCHEMAS AND TABLES
-- ============================================

\echo '[I.1] API_INTERNAL schema'
\ir ../schemas/schema_api_internal_init.sql

\echo '[I.1] Utility tables'
\ir ../schemas/schema_utility_init.sql

\echo '[I.1] Entity tables'
\ir ../schemas/schema_entity_init.sql

\echo '[I.1] Relation tables'
\ir ../schemas/schema_relation_init.sql



-- ============================================
-- I.2 - CONSTRAINTS
-- ============================================

\echo '[I.2] Constraints'
\ir ../schemas/constraints.sql



-- ============================================
-- I.3 - API OBJECTS
-- ============================================

\echo '[I.3] Views'
\ir ../views/views.sql

\echo '[I.3] Functions'
\ir ../functions/functions.sql

\echo '[I.3] Procedures'
\ir ../procedures/procedures.sql



-- ============================================
-- I.4 - SEED (BEFORE TRIGGERS)
-- ============================================

\if :seed
    \echo '[I.4] Seed data (5000 foreigners)'
    \ir ../seeds/FNMS_SEED_5000_19_TABLES.sql
\else
    \echo '[I.4] Seed skipped'
\endif



-- ============================================
-- I.5 - INDEXES (AFTER SEED)
-- ============================================

\echo '[I.5] Indexes'
\ir ../schemas/indexes.sql



-- ============================================
-- I.6 - TRIGGERS AND CASCADES
-- ============================================

\echo '[I.6] Triggers'
\ir ../triggers_cascades/triggers.sql

\echo '[I.6] Cascades'
\ir ../triggers_cascades/cascades.sql



-- ============================================
-- I.7 - EXPIRATION
-- ============================================

\echo '[I.7] Expiring outdated documents and permits'
\unset QUIET
CALL API_INTERNAL.Expire_Outdated_Statuses();
\set QUIET on

-- Nightly run at 00:05 if pg_cron is installed (e.g. Neon)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_extension AS AExtension
        WHERE AExtension.extname = 'pg_cron'
    ) THEN
        PERFORM cron.schedule(
            'fnms_expire_statuses',
            '5 0 * * *',
            'CALL API_INTERNAL.Expire_Outdated_Statuses()'
        );
        RAISE WARNING '[I.7] Nightly expiration scheduled with pg_cron';
    ELSE
        RAISE WARNING '[I.7] pg_cron not installed: call API_INTERNAL.Expire_Outdated_Statuses() daily from the API';
    END IF;
END;
$$;



-- ============================================
-- I.8 - SUMMARY
-- ============================================

\echo '[I.8] Installation summary'
\unset QUIET

SELECT
    (SELECT COUNT(*) FROM information_schema.tables ATable
      WHERE ATable.table_schema IN ('app_internal', 'entity', 'relation')
        AND ATable.table_type = 'BASE TABLE') AS Tables,
    (SELECT COUNT(*) FROM information_schema.views AView
      WHERE AView.table_schema = 'api_internal') AS Views,
    (SELECT COUNT(*) FROM pg_proc AProc
      WHERE AProc.pronamespace IN ('api_internal'::regnamespace, 'app_internal'::regnamespace)) AS Routines,
    (SELECT COUNT(*) FROM pg_indexes AIndex
      WHERE AIndex.schemaname IN ('app_internal', 'entity', 'relation')
        AND AIndex.indexname LIKE 'idx\_%') AS Indexes,
    (SELECT COUNT(*) FROM pg_trigger ATrigger
      WHERE NOT ATrigger.tgisinternal) AS Triggers,
    (SELECT COUNT(*) FROM ENTITY.Foreigners) AS Foreigners;
