-- ============================================
-- D - CASCADES
-- ============================================



-- ============================================
-- D.0 - RESIDENCIES
-- ============================================

BEGIN;

ALTER TABLE ENTITY.Residencies
DROP CONSTRAINT IF EXISTS fk_residencies_foreigner;

ALTER TABLE ENTITY.Residencies
ADD CONSTRAINT fk_residencies_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;



-- ============================================
-- D.1 - HAS TRAVEL DOCUMENT
-- ============================================

BEGIN;

ALTER TABLE RELATION.Has_Travel_Document
DROP CONSTRAINT IF EXISTS has_travel_document_foreigner_id_fkey;

ALTER TABLE RELATION.Has_Travel_Document
DROP CONSTRAINT IF EXISTS fk_has_travel_document_foreigner;

ALTER TABLE RELATION.Has_Travel_Document
ADD CONSTRAINT fk_has_travel_document_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;



-- ============================================
-- D.2 - HAS TRAVEL RECORD
-- ============================================

BEGIN;

ALTER TABLE RELATION.Has_Travel_Record
DROP CONSTRAINT IF EXISTS has_travel_record_foreigner_id_fkey;

ALTER TABLE RELATION.Has_Travel_Record
DROP CONSTRAINT IF EXISTS fk_has_travel_record_foreigner;

ALTER TABLE RELATION.Has_Travel_Record
ADD CONSTRAINT fk_has_travel_record_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;



-- ============================================
-- D.3 - SUBJECTED TO
-- ============================================

BEGIN;

ALTER TABLE RELATION.Subjected_To
DROP CONSTRAINT IF EXISTS subjected_to_foreigner_id_fkey;

ALTER TABLE RELATION.Subjected_To
DROP CONSTRAINT IF EXISTS fk_subjected_to_foreigner;

ALTER TABLE RELATION.Subjected_To
ADD CONSTRAINT fk_subjected_to_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;



-- ============================================
-- D.4 - HAS VISA OR PERMIT
-- ============================================

BEGIN;

ALTER TABLE RELATION.Has_Visa_Or_Permit
DROP CONSTRAINT IF EXISTS has_visa_or_permit_foreigner_id_fkey;

ALTER TABLE RELATION.Has_Visa_Or_Permit
DROP CONSTRAINT IF EXISTS fk_has_visa_or_permit_foreigner;

ALTER TABLE RELATION.Has_Visa_Or_Permit
ADD CONSTRAINT fk_has_visa_or_permit_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;



-- ============================================
-- D.5 - UPDATES
-- ============================================

BEGIN;

ALTER TABLE RELATION.Updates
DROP CONSTRAINT IF EXISTS updates_foreigner_id_fkey;

ALTER TABLE RELATION.Updates
DROP CONSTRAINT IF EXISTS fk_updates_foreigner;

ALTER TABLE RELATION.Updates
ADD CONSTRAINT fk_updates_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;
