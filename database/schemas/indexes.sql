-- ============================================
-- X - INDEXES
-- ============================================
-- PostgreSQL indexes PRIMARY KEY and UNIQUE columns automatically, but not foreign keys.
-- Created after the seed: building once is faster than updating per inserted row.

BEGIN;



-- ============================================
-- X.0 - FOREIGNER LOOKUPS
-- ============================================
-- Checkpoint, travel history and every ON DELETE CASCADE path from ENTITY.Foreigners

CREATE INDEX IF NOT EXISTS idx_has_travel_document_foreigner_id
ON RELATION.Has_Travel_Document (Foreigner_ID);

CREATE INDEX IF NOT EXISTS idx_has_travel_record_foreigner_id
ON RELATION.Has_Travel_Record (Foreigner_ID);

CREATE INDEX IF NOT EXISTS idx_subjected_to_foreigner_id
ON RELATION.Subjected_To (Foreigner_ID);

CREATE INDEX IF NOT EXISTS idx_has_visa_or_permit_foreigner_id
ON RELATION.Has_Visa_Or_Permit (Foreigner_ID);

CREATE INDEX IF NOT EXISTS idx_updates_foreigner_id
ON RELATION.Updates (Foreigner_ID);



-- ============================================
-- X.1 - DOCUMENT USAGE
-- ============================================
-- T.1 protection triggers and B.10 check whether a document was used in travel

CREATE INDEX IF NOT EXISTS idx_used_in_travel_document_id
ON RELATION.Used_In_Travel (Document_ID);



-- ============================================
-- X.2 - QUERY LOG TIMELINE
-- ============================================
-- Audit screen: ORDER BY Execution_Timestamp DESC LIMIT n (BRIN cannot return rows in order)

CREATE INDEX IF NOT EXISTS idx_system_query_logs_execution_timestamp
ON APP_INTERNAL.System_Query_Logs (Execution_Timestamp DESC);


COMMIT;

ANALYZE;
