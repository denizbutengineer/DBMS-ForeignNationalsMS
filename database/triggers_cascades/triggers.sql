
-- ============================================
-- T - TRIGGERS
-- ============================================

BEGIN;


-- ============================================
-- T.0 - VISA AND PERMIT INTEGRITY TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Permit_Category()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Valid_From DATE;
    v_Valid_Until DATE;
    v_Max_Allowed_Days INTEGER;
BEGIN

    SELECT
        AVP.Valid_From,
        AVP.Valid_Until,
        APT.Max_Allowed_Days
    INTO
        v_Valid_From,
        v_Valid_Until,
        v_Max_Allowed_Days

    FROM ENTITY.Visas_And_Permits AS AVP

    INNER JOIN ENTITY.Permit_Types AS APT
        ON APT.Type_Name = NEW.Type_Name

    WHERE AVP.Visa_Permit_ID = NEW.Visa_Permit_ID

    FOR SHARE OF AVP, APT;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Permit or permit type not found'
            USING ERRCODE = 'FN001';
    END IF;

    IF NOT API_INTERNAL.Validate_Permit_Duration(
        v_Valid_From,
        v_Valid_Until,
        v_Max_Allowed_Days
    ) THEN
        RAISE EXCEPTION
            'Permit % exceeds the maximum duration of type %',
            NEW.Visa_Permit_ID,
            NEW.Type_Name
            USING ERRCODE = 'FN002';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_permit_category
ON RELATION.Categorized;

CREATE TRIGGER trg_validate_permit_category
AFTER INSERT OR UPDATE
ON RELATION.Categorized
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Permit_Category();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Permit_Dates()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Max_Allowed_Days INTEGER;
BEGIN

    SELECT APT.Max_Allowed_Days
    INTO v_Max_Allowed_Days

    FROM RELATION.Categorized AS AC

    INNER JOIN ENTITY.Permit_Types AS APT
        ON APT.Type_Name = AC.Type_Name

    WHERE AC.Visa_Permit_ID = NEW.Visa_Permit_ID

    FOR SHARE OF AC, APT;

    IF FOUND THEN

        IF NOT API_INTERNAL.Validate_Permit_Duration(
            NEW.Valid_From,
            NEW.Valid_Until,
            v_Max_Allowed_Days
        ) THEN
            RAISE EXCEPTION
                'Permit % dates exceed the allowed duration',
                NEW.Visa_Permit_ID
                USING ERRCODE = 'FN002';
        END IF;

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_permit_dates
ON ENTITY.Visas_And_Permits;

CREATE TRIGGER trg_validate_permit_dates
AFTER UPDATE OF Valid_From, Valid_Until
ON ENTITY.Visas_And_Permits
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Permit_Dates();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Permit_Type_Limit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1

        FROM RELATION.Categorized AS AC

        INNER JOIN ENTITY.Visas_And_Permits AS AVP
            ON AVP.Visa_Permit_ID = AC.Visa_Permit_ID

        WHERE AC.Type_Name = NEW.Type_Name

          AND NOT API_INTERNAL.Validate_Permit_Duration(
              AVP.Valid_From,
              AVP.Valid_Until,
              NEW.Max_Allowed_Days
          )
    ) THEN

        RAISE EXCEPTION
            'New duration limit for type % conflicts with existing permits',
            NEW.Type_Name
            USING ERRCODE = 'FN004';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_permit_type_limit
ON ENTITY.Permit_Types;

CREATE TRIGGER trg_validate_permit_type_limit
BEFORE UPDATE OF Max_Allowed_Days
ON ENTITY.Permit_Types
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Permit_Type_Limit();



-- ============================================
-- T.1 - TRAVEL DOCUMENT INTEGRITY TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Travel_Document_Ownership()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    PERFORM 1

    FROM RELATION.Has_Travel_Record AS AHTR

    INNER JOIN RELATION.Has_Travel_Document AS AHTD
        ON AHTD.Foreigner_ID = AHTR.Foreigner_ID

    WHERE AHTR.Travel_Record_ID = NEW.Travel_Record_ID
      AND AHTD.Document_ID = NEW.Document_ID

    FOR SHARE OF AHTR, AHTD;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Document % does not belong to the foreigner associated with travel record %',
            NEW.Document_ID,
            NEW.Travel_Record_ID
            USING ERRCODE = 'FN005';

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_travel_document_ownership
ON RELATION.Used_In_Travel;

CREATE TRIGGER trg_validate_travel_document_ownership
AFTER INSERT OR UPDATE
ON RELATION.Used_In_Travel
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Travel_Document_Ownership();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Protect_Document_Relationships()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF TG_OP = 'DELETE' THEN

        IF NOT EXISTS (
            SELECT 1
            FROM ENTITY.Foreigners AS AF
            WHERE AF.Foreigner_ID = OLD.Foreigner_ID
        ) THEN
            RETURN OLD;
        END IF;

        IF EXISTS (
            SELECT 1
            FROM RELATION.Used_In_Travel AS AUT
            WHERE AUT.Document_ID = OLD.Document_ID
        ) THEN

            RAISE EXCEPTION
                'Document % is referenced by existing travel records',
                OLD.Document_ID
                USING ERRCODE = 'FN006';

        END IF;

        RETURN OLD;

    END IF;

    IF (
        NEW.Document_ID IS DISTINCT FROM OLD.Document_ID
        OR
        NEW.Foreigner_ID IS DISTINCT FROM OLD.Foreigner_ID
    ) THEN

        IF EXISTS (
            SELECT 1
            FROM RELATION.Used_In_Travel AS AUT
            WHERE AUT.Document_ID = OLD.Document_ID
        ) THEN

            RAISE EXCEPTION
                'Cannot change ownership of document % while it is used in travel records',
                OLD.Document_ID
                USING ERRCODE = 'FN006';

        END IF;

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_protect_document_relationships
ON RELATION.Has_Travel_Document;

CREATE TRIGGER trg_protect_document_relationships
BEFORE UPDATE OR DELETE
ON RELATION.Has_Travel_Document
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Protect_Document_Relationships();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Protect_Travel_Record_Relationships()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF TG_OP = 'DELETE' THEN

        IF NOT EXISTS (
            SELECT 1
            FROM ENTITY.Foreigners AS AF
            WHERE AF.Foreigner_ID = OLD.Foreigner_ID
        ) THEN
            RETURN OLD;
        END IF;

        IF EXISTS (
            SELECT 1
            FROM RELATION.Used_In_Travel AS AUT
            WHERE AUT.Travel_Record_ID = OLD.Travel_Record_ID
        ) THEN

            RAISE EXCEPTION
                'Travel record % has an associated travel document',
                OLD.Travel_Record_ID
                USING ERRCODE = 'FN006';

        END IF;

        RETURN OLD;

    END IF;

    IF (
        NEW.Travel_Record_ID IS DISTINCT FROM OLD.Travel_Record_ID
        OR
        NEW.Foreigner_ID IS DISTINCT FROM OLD.Foreigner_ID
    ) THEN

        IF EXISTS (
            SELECT 1
            FROM RELATION.Used_In_Travel AS AUT
            WHERE AUT.Travel_Record_ID = OLD.Travel_Record_ID
        ) THEN

            RAISE EXCEPTION
                'Cannot change the owner of travel record % while its document relationship exists',
                OLD.Travel_Record_ID
                USING ERRCODE = 'FN006';

        END IF;

    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_protect_travel_record_relationships
ON RELATION.Has_Travel_Record;

CREATE TRIGGER trg_protect_travel_record_relationships
BEFORE UPDATE OR DELETE
ON RELATION.Has_Travel_Record
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Protect_Travel_Record_Relationships();


-- ============================================
-- T.2 - ENTRY AND EXIT INTEGRITY TRIGGERS
-- ============================================


CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Border_Exit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM RELATION.Records_Entry AS AEntry
        WHERE AEntry.Travel_Record_ID = NEW.Travel_Record_ID
    ) THEN
        RAISE EXCEPTION
            'Cannot register exit without official entry'
            USING ERRCODE = 'FN004';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM ENTITY.Travel_Records AS ATR
        WHERE ATR.Travel_Record_ID = NEW.Travel_Record_ID
          AND ATR.Exit_Date_Time IS NOT NULL
          AND ATR.Exit_Border_Line IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'Travel record has incomplete exit information'
            USING ERRCODE = 'FN002';
    END IF;

    RETURN NEW;

END;
$$;

DROP TRIGGER IF EXISTS trg_validate_border_exit
ON RELATION.Records_Exit;

CREATE TRIGGER trg_validate_border_exit
BEFORE INSERT OR UPDATE
ON RELATION.Records_Exit
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Border_Exit();




CREATE OR REPLACE FUNCTION API_INTERNAL.T_Protect_Official_Entry()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM RELATION.Records_Exit AS AExit
        WHERE AExit.Travel_Record_ID =
              OLD.Travel_Record_ID
    ) THEN

        RAISE EXCEPTION
            'Cannot delete entry with an existing exit'
            USING ERRCODE = 'FN006';

    END IF;

    RETURN OLD;

END;
$$;


DROP TRIGGER IF EXISTS trg_protect_official_entry
ON RELATION.Records_Entry;

CREATE TRIGGER trg_protect_official_entry
BEFORE DELETE
ON RELATION.Records_Entry
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Protect_Official_Entry();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Border_Entry()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Foreigner_ID BIGINT;
BEGIN

    SELECT AHTR.Foreigner_ID
    INTO v_Foreigner_ID
    FROM RELATION.Has_Travel_Record AS AHTR
    INNER JOIN RELATION.Used_In_Travel AS AUT
        ON AUT.Travel_Record_ID = AHTR.Travel_Record_ID
    WHERE AHTR.Travel_Record_ID = NEW.Travel_Record_ID;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Travel record % requires a foreigner and document',
            NEW.Travel_Record_ID
            USING ERRCODE = 'FN002';
    END IF;

    PERFORM 1
    FROM ENTITY.Foreigners AS AF
    WHERE AF.Foreigner_ID = v_Foreigner_ID
    FOR NO KEY UPDATE OF AF;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Foreigner % does not exist',
            v_Foreigner_ID
            USING ERRCODE = 'FN001';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM RELATION.Has_Travel_Record AS AHTR

        INNER JOIN RELATION.Records_Entry AS ARE
            ON ARE.Travel_Record_ID = AHTR.Travel_Record_ID

        LEFT JOIN RELATION.Records_Exit AS ARX
            ON ARX.Travel_Record_ID = AHTR.Travel_Record_ID

        WHERE AHTR.Foreigner_ID = v_Foreigner_ID
          AND AHTR.Travel_Record_ID <> NEW.Travel_Record_ID
          AND ARX.Travel_Record_ID IS NULL
    ) THEN
        RAISE EXCEPTION
            'Foreigner % already has an active travel record',
            v_Foreigner_ID
            USING ERRCODE = 'FN004';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_border_entry
ON RELATION.Records_Entry;

CREATE TRIGGER trg_validate_border_entry
BEFORE INSERT OR UPDATE
ON RELATION.Records_Entry
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Border_Entry();


-- ============================================
-- T.3 - CASCADE CLEANUP TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Cleanup_Travel_Record()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM ENTITY.Foreigners AS AF
        WHERE AF.Foreigner_ID = OLD.Foreigner_ID
    ) THEN
        RETURN OLD;
    END IF;

    DELETE FROM RELATION.Records_Exit
    WHERE Travel_Record_ID = OLD.Travel_Record_ID;

    DELETE FROM RELATION.Records_Entry
    WHERE Travel_Record_ID = OLD.Travel_Record_ID;

    DELETE FROM RELATION.Used_In_Travel
    WHERE Travel_Record_ID = OLD.Travel_Record_ID;

    DELETE FROM ENTITY.Travel_Records
    WHERE Travel_Record_ID = OLD.Travel_Record_ID;

    RETURN OLD;

END;
$$;


DROP TRIGGER IF EXISTS trg_cleanup_travel_record
ON RELATION.Has_Travel_Record;

CREATE TRIGGER trg_cleanup_travel_record
AFTER DELETE
ON RELATION.Has_Travel_Record
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Cleanup_Travel_Record();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Cleanup_Travel_Document()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM ENTITY.Foreigners AS AF
        WHERE AF.Foreigner_ID = OLD.Foreigner_ID
    ) THEN
        RETURN OLD;
    END IF;

    DELETE FROM RELATION.Used_In_Travel
    WHERE Document_ID = OLD.Document_ID;

    DELETE FROM ENTITY.Travel_Documents
    WHERE Document_ID = OLD.Document_ID;

    RETURN OLD;

END;
$$;


DROP TRIGGER IF EXISTS trg_cleanup_travel_document
ON RELATION.Has_Travel_Document;

CREATE TRIGGER trg_cleanup_travel_document
AFTER DELETE
ON RELATION.Has_Travel_Document
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Cleanup_Travel_Document();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Cleanup_Visa_Permit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM ENTITY.Foreigners AS AF
        WHERE AF.Foreigner_ID = OLD.Foreigner_ID
    ) THEN
        RETURN OLD;
    END IF;

    DELETE FROM RELATION.Categorized
    WHERE Visa_Permit_ID = OLD.Visa_Permit_ID;

    DELETE FROM ENTITY.Visas_And_Permits
    WHERE Visa_Permit_ID = OLD.Visa_Permit_ID;

    RETURN OLD;

END;
$$;


DROP TRIGGER IF EXISTS trg_cleanup_visa_permit
ON RELATION.Has_Visa_Or_Permit;

CREATE TRIGGER trg_cleanup_visa_permit
AFTER DELETE
ON RELATION.Has_Visa_Or_Permit
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Cleanup_Visa_Permit();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Cleanup_Restriction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM ENTITY.Foreigners AS AF
        WHERE AF.Foreigner_ID = OLD.Foreigner_ID
    ) THEN
        RETURN OLD;
    END IF;

    DELETE FROM ENTITY.Restrictions
    WHERE Restriction_Decision_No = OLD.Restriction_Decision_No;

    RETURN OLD;

END;
$$;


DROP TRIGGER IF EXISTS trg_cleanup_restriction
ON RELATION.Subjected_To;

CREATE TRIGGER trg_cleanup_restriction
AFTER DELETE
ON RELATION.Subjected_To
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Cleanup_Restriction();



-- ============================================
-- T.4 - ENTRY RESTRICTION TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Entry_Restriction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Entry_Date_Time TIMESTAMPTZ;
BEGIN

    SELECT ATR.Entry_Date_Time
    INTO v_Entry_Date_Time
    FROM ENTITY.Travel_Records AS ATR
    WHERE ATR.Travel_Record_ID = NEW.Travel_Record_ID;

    IF API_INTERNAL.Has_Restriction_On_Date(
        NEW.Foreigner_ID,
        v_Entry_Date_Time::DATE
    ) THEN
        RAISE EXCEPTION
            'Foreigner % has an active entry restriction on %',
            NEW.Foreigner_ID,
            v_Entry_Date_Time::DATE
            USING ERRCODE = 'FN003';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_entry_restriction
ON RELATION.Has_Travel_Record;

CREATE TRIGGER trg_validate_entry_restriction
BEFORE INSERT OR UPDATE OF Foreigner_ID, Travel_Record_ID
ON RELATION.Has_Travel_Record
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Entry_Restriction();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Entry_Date_Restriction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Foreigner_ID BIGINT;
BEGIN

    SELECT AHTR.Foreigner_ID
    INTO v_Foreigner_ID
    FROM RELATION.Has_Travel_Record AS AHTR
    WHERE AHTR.Travel_Record_ID = NEW.Travel_Record_ID;

    IF FOUND AND API_INTERNAL.Has_Restriction_On_Date(
        v_Foreigner_ID,
        NEW.Entry_Date_Time::DATE
    ) THEN
        RAISE EXCEPTION
            'Foreigner % has an active entry restriction on %',
            v_Foreigner_ID,
            NEW.Entry_Date_Time::DATE
            USING ERRCODE = 'FN003';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_entry_date_restriction
ON ENTITY.Travel_Records;

CREATE TRIGGER trg_validate_entry_date_restriction
BEFORE UPDATE OF Entry_Date_Time
ON ENTITY.Travel_Records
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Entry_Date_Restriction();



-- ============================================
-- T.5 - EXPIRATION STATUS TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Normalize_Document_Status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NEW.Document_Status = 'Valid'
       AND NEW.Expiration_Date < CURRENT_DATE THEN
        NEW.Document_Status := 'Expired';

    ELSIF TG_OP = 'UPDATE'
       AND OLD.Document_Status = 'Expired'
       AND NEW.Document_Status = 'Expired'
       AND NEW.Expiration_Date IS DISTINCT FROM OLD.Expiration_Date
       AND NEW.Expiration_Date >= CURRENT_DATE THEN
        -- Renewal: expiry date moved into the future
        NEW.Document_Status := 'Valid';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_normalize_document_status
ON ENTITY.Travel_Documents;

CREATE TRIGGER trg_normalize_document_status
BEFORE INSERT OR UPDATE OF Expiration_Date, Document_Status
ON ENTITY.Travel_Documents
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Normalize_Document_Status();



CREATE OR REPLACE FUNCTION API_INTERNAL.T_Normalize_Permit_Status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NEW.Permit_Status = 'Valid'
       AND NEW.Valid_Until < CURRENT_DATE THEN
        NEW.Permit_Status := 'Expired';

    ELSIF TG_OP = 'UPDATE'
       AND OLD.Permit_Status = 'Expired'
       AND NEW.Permit_Status = 'Expired'
       AND NEW.Valid_Until IS DISTINCT FROM OLD.Valid_Until
       AND NEW.Valid_Until >= CURRENT_DATE THEN
        -- Renewal: validity extended into the future
        NEW.Permit_Status := 'Valid';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_normalize_permit_status
ON ENTITY.Visas_And_Permits;

CREATE TRIGGER trg_normalize_permit_status
BEFORE INSERT OR UPDATE OF Valid_Until, Permit_Status
ON ENTITY.Visas_And_Permits
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Normalize_Permit_Status();



-- ============================================
-- T.6 - FOREIGNER UPDATE TRACKING
-- ============================================

-- The API sets fnms.staff_id per transaction: set_config('fnms.staff_id', <id>, true)
CREATE OR REPLACE FUNCTION API_INTERNAL.T_Record_Foreigner_Update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Staff_ID BIGINT := NULLIF(current_setting('fnms.staff_id', TRUE), '')::BIGINT;
    v_Foreigner_ID BIGINT;
BEGIN

    IF v_Staff_ID IS NULL THEN
        RETURN NULL;
    END IF;

    IF TG_OP = 'DELETE' THEN
        v_Foreigner_ID := OLD.Foreigner_ID;
    ELSE
        v_Foreigner_ID := NEW.Foreigner_ID;
    END IF;

    INSERT INTO RELATION.Updates (Staff_ID, Foreigner_ID)
    SELECT v_Staff_ID, AF.Foreigner_ID
    FROM ENTITY.Foreigners AS AF
    WHERE AF.Foreigner_ID = v_Foreigner_ID
    ON CONFLICT (Staff_ID, Foreigner_ID) DO NOTHING;

    RETURN NULL;

END;
$$;


DROP TRIGGER IF EXISTS trg_record_foreigner_update
ON ENTITY.Foreigners;

CREATE TRIGGER trg_record_foreigner_update
AFTER INSERT OR UPDATE
ON ENTITY.Foreigners
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Record_Foreigner_Update();


DROP TRIGGER IF EXISTS trg_record_foreigner_extra_update
ON ENTITY.Foreigner_Extra_Information;

CREATE TRIGGER trg_record_foreigner_extra_update
AFTER INSERT OR UPDATE OR DELETE
ON ENTITY.Foreigner_Extra_Information
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Record_Foreigner_Update();



-- ============================================
-- T.7 - APPEND-ONLY QUERY LOG
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Protect_Query_Logs()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    RAISE EXCEPTION
        'System query logs are append-only (% is not allowed)',
        TG_OP
        USING ERRCODE = 'FN006';

END;
$$;


DROP TRIGGER IF EXISTS trg_protect_query_logs
ON APP_INTERNAL.System_Query_Logs;

CREATE TRIGGER trg_protect_query_logs
BEFORE UPDATE OR DELETE
ON APP_INTERNAL.System_Query_Logs
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Protect_Query_Logs();


DROP TRIGGER IF EXISTS trg_protect_query_logs_truncate
ON APP_INTERNAL.System_Query_Logs;

CREATE TRIGGER trg_protect_query_logs_truncate
BEFORE TRUNCATE
ON APP_INTERNAL.System_Query_Logs
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Protect_Query_Logs();



-- ============================================
-- T.8 - ROLE AUTHORIZATION
-- ============================================

-- Allowed roles come from the trigger arguments; one check per statement.
-- Deletes are checked inside B.7 and B.10-B.13.
CREATE OR REPLACE FUNCTION API_INTERNAL.T_Check_Staff_Role()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    PERFORM API_INTERNAL.Assert_Staff_Role(VARIADIC TG_ARGV);

    RETURN NULL;

END;
$$;


-- REGISTRATION: ALL ROLES

DROP TRIGGER IF EXISTS trg_role_foreigners
ON ENTITY.Foreigners;

CREATE TRIGGER trg_role_foreigners
BEFORE INSERT OR UPDATE
ON ENTITY.Foreigners
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Official', 'Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_foreigner_extra_information
ON ENTITY.Foreigner_Extra_Information;

CREATE TRIGGER trg_role_foreigner_extra_information
BEFORE INSERT OR UPDATE
ON ENTITY.Foreigner_Extra_Information
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Official', 'Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_travel_documents
ON ENTITY.Travel_Documents;

CREATE TRIGGER trg_role_travel_documents
BEFORE INSERT OR UPDATE
ON ENTITY.Travel_Documents
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Official', 'Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_has_travel_document
ON RELATION.Has_Travel_Document;

CREATE TRIGGER trg_role_has_travel_document
BEFORE INSERT OR UPDATE
ON RELATION.Has_Travel_Document
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Official', 'Border Police', 'Migration Officer', 'Admin');


-- BORDER OPERATIONS

DROP TRIGGER IF EXISTS trg_role_travel_records
ON ENTITY.Travel_Records;

CREATE TRIGGER trg_role_travel_records
BEFORE INSERT OR UPDATE
ON ENTITY.Travel_Records
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_has_travel_record
ON RELATION.Has_Travel_Record;

CREATE TRIGGER trg_role_has_travel_record
BEFORE INSERT OR UPDATE
ON RELATION.Has_Travel_Record
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_used_in_travel
ON RELATION.Used_In_Travel;

CREATE TRIGGER trg_role_used_in_travel
BEFORE INSERT OR UPDATE
ON RELATION.Used_In_Travel
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_records_entry
ON RELATION.Records_Entry;

CREATE TRIGGER trg_role_records_entry
BEFORE INSERT OR UPDATE
ON RELATION.Records_Entry
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Border Police', 'Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_records_exit
ON RELATION.Records_Exit;

CREATE TRIGGER trg_role_records_exit
BEFORE INSERT OR UPDATE
ON RELATION.Records_Exit
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Border Police', 'Migration Officer', 'Admin');


-- PERMITS, RESIDENCY AND RESTRICTIONS

DROP TRIGGER IF EXISTS trg_role_visas_and_permits
ON ENTITY.Visas_And_Permits;

CREATE TRIGGER trg_role_visas_and_permits
BEFORE INSERT OR UPDATE
ON ENTITY.Visas_And_Permits
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_has_visa_or_permit
ON RELATION.Has_Visa_Or_Permit;

CREATE TRIGGER trg_role_has_visa_or_permit
BEFORE INSERT OR UPDATE
ON RELATION.Has_Visa_Or_Permit
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_categorized
ON RELATION.Categorized;

CREATE TRIGGER trg_role_categorized
BEFORE INSERT OR UPDATE
ON RELATION.Categorized
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_residencies
ON ENTITY.Residencies;

CREATE TRIGGER trg_role_residencies
BEFORE INSERT OR UPDATE
ON ENTITY.Residencies
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_restrictions
ON ENTITY.Restrictions;

CREATE TRIGGER trg_role_restrictions
BEFORE INSERT OR UPDATE
ON ENTITY.Restrictions
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');

DROP TRIGGER IF EXISTS trg_role_subjected_to
ON RELATION.Subjected_To;

CREATE TRIGGER trg_role_subjected_to
BEFORE INSERT OR UPDATE
ON RELATION.Subjected_To
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Migration Officer', 'Admin');


-- USER MANAGEMENT

DROP TRIGGER IF EXISTS trg_role_system_users
ON APP_INTERNAL.System_Users;

CREATE TRIGGER trg_role_system_users
BEFORE INSERT OR UPDATE
ON APP_INTERNAL.System_Users
FOR EACH STATEMENT
EXECUTE FUNCTION API_INTERNAL.T_Check_Staff_Role('Admin');



-- ============================================
-- T.9 - EXIT CONSISTENCY
-- ============================================

-- Exit fields and RELATION.Records_Exit must agree; checked at commit (B.6 writes both)
CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Exit_Consistency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_Travel_Record_ID BIGINT;
    v_Has_Exit_Fields BOOLEAN;
    v_Has_Exit_Record BOOLEAN;
BEGIN

    IF TG_OP = 'DELETE' THEN
        v_Travel_Record_ID := OLD.Travel_Record_ID;
    ELSE
        v_Travel_Record_ID := NEW.Travel_Record_ID;
    END IF;

    SELECT
        ATR.Exit_Date_Time IS NOT NULL,
        EXISTS (
            SELECT 1
            FROM RELATION.Records_Exit AS ARX
            WHERE ARX.Travel_Record_ID = ATR.Travel_Record_ID
        )
    INTO v_Has_Exit_Fields, v_Has_Exit_Record
    FROM ENTITY.Travel_Records AS ATR
    WHERE ATR.Travel_Record_ID = v_Travel_Record_ID;

    -- Travel record deleted in the same transaction
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    IF v_Has_Exit_Fields AND NOT v_Has_Exit_Record THEN
        RAISE EXCEPTION
            'Travel record % has exit information without an official exit',
            v_Travel_Record_ID
            USING ERRCODE = 'FN004';
    END IF;

    IF v_Has_Exit_Record AND NOT v_Has_Exit_Fields THEN
        RAISE EXCEPTION
            'Travel record % has an official exit without exit information',
            v_Travel_Record_ID
            USING ERRCODE = 'FN004';
    END IF;

    RETURN NULL;

END;
$$;


DROP TRIGGER IF EXISTS trg_exit_consistency_record
ON ENTITY.Travel_Records;

CREATE CONSTRAINT TRIGGER trg_exit_consistency_record
AFTER INSERT OR UPDATE OF Exit_Date_Time, Exit_Border_Line
ON ENTITY.Travel_Records
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Exit_Consistency();


DROP TRIGGER IF EXISTS trg_exit_consistency_official
ON RELATION.Records_Exit;

CREATE CONSTRAINT TRIGGER trg_exit_consistency_official
AFTER INSERT OR DELETE
ON RELATION.Records_Exit
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Exit_Consistency();



-- ============================================
-- T.10 - DATE OF BIRTH
-- ============================================

CREATE OR REPLACE FUNCTION API_INTERNAL.T_Validate_Date_Of_Birth()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NEW.Date_Of_Birth > CURRENT_DATE THEN
        RAISE EXCEPTION
            'Date of birth % cannot be in the future',
            NEW.Date_Of_Birth
            USING ERRCODE = 'FN002';
    END IF;

    IF NEW.Date_Of_Birth < DATE '1900-01-01' THEN
        RAISE EXCEPTION
            'Date of birth % is before 1900-01-01',
            NEW.Date_Of_Birth
            USING ERRCODE = 'FN002';
    END IF;

    RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS trg_validate_date_of_birth
ON ENTITY.Foreigners;

CREATE TRIGGER trg_validate_date_of_birth
BEFORE INSERT OR UPDATE OF Date_Of_Birth
ON ENTITY.Foreigners
FOR EACH ROW
EXECUTE FUNCTION API_INTERNAL.T_Validate_Date_Of_Birth();


COMMIT;
