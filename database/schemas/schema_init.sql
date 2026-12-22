BEGIN;

-- 1. Internal System
\ir utility_init.sql

-- 2. Entity Tables
\ir schema_entity_init.sql

-- 3. Relationship Tables
\ir schema_relation_init.sql

COMMIT;