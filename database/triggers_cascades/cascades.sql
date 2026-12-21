
-- ============================================
-- D - CASCADES
-- ============================================



-- ============================================
-- D.0 - RESIDENCIES
-- ============================================

BEGIN;

ALTER TABLE ENTITY.Residencies
DROP CONSTRAINT fk_residencies_foreigner;

ALTER TABLE ENTITY.Residencies
ADD CONSTRAINT fk_residencies_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;

COMMIT;