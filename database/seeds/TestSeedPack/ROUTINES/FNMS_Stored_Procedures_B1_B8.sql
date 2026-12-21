-- ============================================================
-- FNMS - API INTERNAL STORED PROCEDURES (B.1 - B.8)
-- PostgreSQL / PL/pgSQL
-- Draft for review and execution in DbGate.
--
-- Expected: current 20-table schema including ENTITY.Offices and
-- ENTITY.Appointments.Office_ID; utility functions and API_INTERNAL
-- schema already created. Table aliases always use A prefix.
--
-- IMPORTANT:
-- * No COMMIT/ROLLBACK inside routines. Each CALL participates in
--   the caller's transaction. On exception, changes roll back.
-- * Run B.7 only after confirming the project's retention policy.
-- * B.7 performs EXPLICIT dependent deletes; it does NOT install
--   ON DELETE CASCADE FK definitions.
-- * B.8 does NOT automatically intercept SQL statements.
-- ============================================================

-- ===============================
-- B.1 - UPDATE OFFICE ADDRESS
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Update_Office_Address(
    IN p_Office_ID BIGINT,
    IN p_New_Address VARCHAR(100)
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_New_Address IS NULL OR BTRIM(p_New_Address) = '' THEN
        RAISE EXCEPTION 'Office address cannot be empty';
    END IF;

    UPDATE ENTITY.Offices
    SET Address = p_New_Address
    WHERE Office_ID = p_Office_ID;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Office_ID % not found', p_Office_ID;
    END IF;
END;
$$;


-- ===============================
-- B.2 - ASSIGN APPOINTMENT STAFF
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Assign_Appointment_Staff(
    IN p_Appointment_ID BIGINT,
    IN p_Staff_ID BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_Staff_ID IS NULL THEN
        RAISE EXCEPTION 'Staff_ID cannot be NULL when assigning staff';
    END IF;

    -- FK on Appointments.Staff_ID verifies that this staff user exists.
    UPDATE ENTITY.Appointments
    SET Staff_ID = p_Staff_ID
    WHERE Appointment_ID = p_Appointment_ID;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Appointment_ID % not found', p_Appointment_ID;
    END IF;
END;
$$;


-- ===============================
-- B.3 - CREATE APPOINTMENT
-- The final INOUT parameter returns the generated appointment ID.
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Create_Appointment(
    IN p_Foreigner_ID BIGINT,
    IN p_Staff_ID BIGINT,
    IN p_Office_ID BIGINT,
    IN p_Appointment_Date_Time TIMESTAMPTZ,
    IN p_Appointment_Type VARCHAR(100),
    IN p_Appointment_Status VARCHAR(30),
    INOUT p_Created_Appointment_ID BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_Appointment_Date_Time IS NULL
       OR p_Appointment_Type IS NULL OR BTRIM(p_Appointment_Type) = ''
       OR p_Appointment_Status IS NULL OR BTRIM(p_Appointment_Status) = '' THEN
        RAISE EXCEPTION 'Appointment date, type and status are required';
    END IF;

    -- Foreign keys validate Foreigner_ID, Office_ID and optional Staff_ID.
    INSERT INTO ENTITY.Appointments (
        Foreigner_ID, Staff_ID, Office_ID,
        Appointment_Date_Time, Appointment_Type, Appointment_Status
    )
    VALUES (
        p_Foreigner_ID, p_Staff_ID, p_Office_ID,
        p_Appointment_Date_Time, p_Appointment_Type, p_Appointment_Status
    )
    RETURNING Appointment_ID INTO p_Created_Appointment_ID;
END;
$$;


-- ===============================
-- B.4 - ISSUE VISA / PERMIT
-- Reuses A.6 Validate_Permit_Duration().
-- Issuance sets the administrative Permit_Status to 'Valid';
-- the VIEW also considers the start/end dates.
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Issue_Visa_Permit(
    IN p_Foreigner_ID BIGINT,
    IN p_Type_Name VARCHAR(100),
    IN p_Valid_From DATE,
    IN p_Valid_Until DATE,
    INOUT p_Created_Visa_Permit_ID BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_Max_Allowed_Days INTEGER;
BEGIN
    IF p_Type_Name IS NULL OR BTRIM(p_Type_Name) = '' THEN
        RAISE EXCEPTION 'Permit type cannot be empty';
    END IF;

    SELECT APermitType.Max_Allowed_Days
      INTO v_Max_Allowed_Days
    FROM ENTITY.Permit_Types AS APermitType
    WHERE APermitType.Type_Name = p_Type_Name
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Permit type % does not exist', p_Type_Name;
    END IF;

    IF NOT API_INTERNAL.Validate_Permit_Duration(
        p_Valid_From, p_Valid_Until, v_Max_Allowed_Days
    ) THEN
        RAISE EXCEPTION 'Permit dates exceed allowed duration or are invalid';
    END IF;

    INSERT INTO ENTITY.Visas_And_Permits (
        Valid_From, Valid_Until, Permit_Status
    )
    VALUES (p_Valid_From, p_Valid_Until, 'Valid')
    RETURNING Visa_Permit_ID INTO p_Created_Visa_Permit_ID;

    INSERT INTO RELATION.Has_Visa_Or_Permit (
        Visa_Permit_ID, Foreigner_ID
    )
    VALUES (p_Created_Visa_Permit_ID, p_Foreigner_ID);

    INSERT INTO RELATION.Categorized (
        Visa_Permit_ID, Type_Name
    )
    VALUES (p_Created_Visa_Permit_ID, p_Type_Name);
END;
$$;


-- ===============================
-- B.5 - REGISTER BORDER ENTRY
-- Checks person, ownership/status of document, entry restrictions,
-- and an already open officially recorded travel cycle.
-- Does not require a visa: exemptions depend on other business rules.
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Register_Border_Entry(
    IN p_Foreigner_ID BIGINT,
    IN p_Document_ID BIGINT,
    IN p_Staff_ID BIGINT,
    IN p_Entry_Date_Time TIMESTAMPTZ,
    IN p_Entered_Border_Line VARCHAR(100),
    INOUT p_Created_Travel_Record_ID BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_Entry_Date_Time IS NULL
       OR p_Entered_Border_Line IS NULL
       OR BTRIM(p_Entered_Border_Line) = '' THEN
        RAISE EXCEPTION 'Entry time and border line are required';
    END IF;

    -- Serializes concurrent entry creation for the same foreigner
    -- when all entry writers use this procedure (READ COMMITTED).
    PERFORM 1
    FROM ENTITY.Foreigners AS AForeigner
    WHERE AForeigner.Foreigner_ID = p_Foreigner_ID
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Foreigner_ID % not found', p_Foreigner_ID;
    END IF;

    PERFORM 1
    FROM APP_INTERNAL.System_Users AS AStaff
    WHERE AStaff.Staff_ID = p_Staff_ID;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff_ID % not found', p_Staff_ID;
    END IF;

    -- Verify the selected document belongs to this person and is
    -- valid as of the requested entry date.
    PERFORM 1
    FROM ENTITY.Travel_Documents AS ADocument
    INNER JOIN RELATION.Has_Travel_Document AS AHasDocument
        ON ADocument.Document_ID = AHasDocument.Document_ID
    WHERE AHasDocument.Foreigner_ID = p_Foreigner_ID
      AND ADocument.Document_ID = p_Document_ID
      AND ADocument.Document_Status = 'Valid'
      AND ADocument.Expiration_Date >= p_Entry_Date_Time::DATE
      AND (ADocument.Issued_Date IS NULL
           OR ADocument.Issued_Date <= p_Entry_Date_Time::DATE);

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Document % is not valid for foreigner % at entry time',
            p_Document_ID, p_Foreigner_ID;
    END IF;

    -- Test restrictions as of the requested entry date, rather than
    -- using a CURRENT_DATE-only view.
    IF EXISTS (
        SELECT 1
        FROM RELATION.Subjected_To AS ASubjectedTo
        INNER JOIN ENTITY.Restrictions AS ARestriction
            ON ARestriction.Restriction_Decision_No =
               ASubjectedTo.Restriction_Decision_No
        WHERE ASubjectedTo.Foreigner_ID = p_Foreigner_ID
          AND ARestriction.Imposed_Date <= p_Entry_Date_Time::DATE
          AND (
              ARestriction.Expiry_Date IS NULL
              OR ARestriction.Expiry_Date >= p_Entry_Date_Time::DATE
          )
    ) THEN
        RAISE EXCEPTION 'Foreigner % has an active entry restriction',
            p_Foreigner_ID;
    END IF;

    -- Records_Entry and Records_Exit are the authoritative
    -- entry/exit relationships as decided for this project.
    IF EXISTS (
        SELECT 1
        FROM RELATION.Has_Travel_Record AS AHasTravelRecord
        INNER JOIN RELATION.Records_Entry AS AEntry
            ON AEntry.Travel_Record_ID = AHasTravelRecord.Travel_Record_ID
        LEFT JOIN RELATION.Records_Exit AS AExit
            ON AExit.Travel_Record_ID = AEntry.Travel_Record_ID
        WHERE AHasTravelRecord.Foreigner_ID = p_Foreigner_ID
          AND AExit.Travel_Record_ID IS NULL
    ) THEN
        RAISE EXCEPTION 'Foreigner % already has an open travel cycle',
            p_Foreigner_ID;
    END IF;

    INSERT INTO ENTITY.Travel_Records (
        Entry_Date_Time, Entered_Border_Line
    )
    VALUES (
        p_Entry_Date_Time, p_Entered_Border_Line
    )
    RETURNING Travel_Record_ID INTO p_Created_Travel_Record_ID;

    INSERT INTO RELATION.Has_Travel_Record (
        Travel_Record_ID, Foreigner_ID
    )
    VALUES (p_Created_Travel_Record_ID, p_Foreigner_ID);

    INSERT INTO RELATION.Used_In_Travel (
        Travel_Record_ID, Document_ID
    )
    VALUES (p_Created_Travel_Record_ID, p_Document_ID);

    INSERT INTO RELATION.Records_Entry (
        Travel_Record_ID, Staff_ID
    )
    VALUES (p_Created_Travel_Record_ID, p_Staff_ID);
END;
$$;


-- ===============================
-- B.6 - REGISTER BORDER EXIT
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Register_Border_Exit(
    IN p_Travel_Record_ID BIGINT,
    IN p_Staff_ID BIGINT,
    IN p_Exit_Date_Time TIMESTAMPTZ,
    IN p_Exit_Border_Line VARCHAR(100)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_Entry_Date_Time TIMESTAMPTZ;
BEGIN
    IF p_Exit_Date_Time IS NULL
       OR p_Exit_Border_Line IS NULL
       OR BTRIM(p_Exit_Border_Line) = '' THEN
        RAISE EXCEPTION 'Exit time and border line are required';
    END IF;

    SELECT ATravelRecord.Entry_Date_Time
      INTO v_Entry_Date_Time
    FROM ENTITY.Travel_Records AS ATravelRecord
    WHERE ATravelRecord.Travel_Record_ID = p_Travel_Record_ID
      AND ATravelRecord.Exit_Date_Time IS NULL
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Travel record % does not exist or is already closed',
            p_Travel_Record_ID;
    END IF;

    IF p_Exit_Date_Time < v_Entry_Date_Time THEN
        RAISE EXCEPTION 'Exit time cannot be earlier than entry time';
    END IF;

    PERFORM 1
    FROM RELATION.Records_Entry AS AEntry
    WHERE AEntry.Travel_Record_ID = p_Travel_Record_ID;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Travel record % has no official entry', p_Travel_Record_ID;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM RELATION.Records_Exit AS AExit
        WHERE AExit.Travel_Record_ID = p_Travel_Record_ID
    ) THEN
        RAISE EXCEPTION 'Travel record % already has an exit record',
            p_Travel_Record_ID;
    END IF;

    UPDATE ENTITY.Travel_Records
    SET Exit_Date_Time = p_Exit_Date_Time,
        Exit_Border_Line = p_Exit_Border_Line
    WHERE Travel_Record_ID = p_Travel_Record_ID;

    -- FK on Records_Exit.Staff_ID validates the officer.
    INSERT INTO RELATION.Records_Exit (
        Travel_Record_ID, Staff_ID
    )
    VALUES (p_Travel_Record_ID, p_Staff_ID);
END;
$$;


-- ===============================
-- B.7 - PROCESS CITIZENSHIP TRANSITION
-- DANGER: PERMANENT DELETION OF FOREIGNER HISTORY.
-- This intentionally demonstrates the Phase II deletion workflow.
-- Must be confirmed explicitly; retention / audit policy to be decided.
-- Does NOT create ON DELETE CASCADE FK constraints.
-- ===============================
CREATE OR REPLACE PROCEDURE API_INTERNAL.Process_Citizenship_Transition(
    IN p_Foreigner_ID BIGINT,
    IN p_Confirm_Permanent_Deletion BOOLEAN
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_Travel_Record_IDs BIGINT[];
    v_Document_IDs BIGINT[];
    v_Visa_Permit_IDs BIGINT[];
    v_Restriction_IDs BIGINT[];
BEGIN
    IF p_Confirm_Permanent_Deletion IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'Permanent deletion requires explicit TRUE confirmation';
    END IF;

    PERFORM 1
    FROM ENTITY.Foreigners AS AForeigner
    WHERE AForeigner.Foreigner_ID = p_Foreigner_ID
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Foreigner_ID % not found', p_Foreigner_ID;
    END IF;

    SELECT COALESCE(ARRAY_AGG(AHasTravelRecord.Travel_Record_ID), ARRAY[]::BIGINT[])
      INTO v_Travel_Record_IDs
    FROM RELATION.Has_Travel_Record AS AHasTravelRecord
    WHERE AHasTravelRecord.Foreigner_ID = p_Foreigner_ID;

    SELECT COALESCE(ARRAY_AGG(AHasDocument.Document_ID), ARRAY[]::BIGINT[])
      INTO v_Document_IDs
    FROM RELATION.Has_Travel_Document AS AHasDocument
    WHERE AHasDocument.Foreigner_ID = p_Foreigner_ID;

    SELECT COALESCE(ARRAY_AGG(AHasPermit.Visa_Permit_ID), ARRAY[]::BIGINT[])
      INTO v_Visa_Permit_IDs
    FROM RELATION.Has_Visa_Or_Permit AS AHasPermit
    WHERE AHasPermit.Foreigner_ID = p_Foreigner_ID;

    SELECT COALESCE(ARRAY_AGG(ASubjectedTo.Restriction_Decision_No), ARRAY[]::BIGINT[])
      INTO v_Restriction_IDs
    FROM RELATION.Subjected_To AS ASubjectedTo
    WHERE ASubjectedTo.Foreigner_ID = p_Foreigner_ID;

    -- First remove linking records, then entity records (FK order).
    DELETE FROM RELATION.Records_Exit
    WHERE Travel_Record_ID = ANY(v_Travel_Record_IDs);

    DELETE FROM RELATION.Records_Entry
    WHERE Travel_Record_ID = ANY(v_Travel_Record_IDs);

    DELETE FROM RELATION.Used_In_Travel
    WHERE Travel_Record_ID = ANY(v_Travel_Record_IDs);

    DELETE FROM RELATION.Has_Travel_Record
    WHERE Travel_Record_ID = ANY(v_Travel_Record_IDs);

    DELETE FROM RELATION.Has_Travel_Document
    WHERE Document_ID = ANY(v_Document_IDs);

    DELETE FROM RELATION.Categorized
    WHERE Visa_Permit_ID = ANY(v_Visa_Permit_IDs);

    DELETE FROM RELATION.Has_Visa_Or_Permit
    WHERE Visa_Permit_ID = ANY(v_Visa_Permit_IDs);

    DELETE FROM RELATION.Subjected_To
    WHERE Restriction_Decision_No = ANY(v_Restriction_IDs);

    DELETE FROM RELATION.Updates
    WHERE Foreigner_ID = p_Foreigner_ID;

    DELETE FROM ENTITY.Residencies
    WHERE Foreigner_ID = p_Foreigner_ID;

    DELETE FROM ENTITY.Appointments
    WHERE Foreigner_ID = p_Foreigner_ID;

    DELETE FROM ENTITY.Travel_Records
    WHERE Travel_Record_ID = ANY(v_Travel_Record_IDs);

    DELETE FROM ENTITY.Travel_Documents
    WHERE Document_ID = ANY(v_Document_IDs);

    DELETE FROM ENTITY.Visas_And_Permits
    WHERE Visa_Permit_ID = ANY(v_Visa_Permit_IDs);

    DELETE FROM ENTITY.Restrictions
    WHERE Restriction_Decision_No = ANY(v_Restriction_IDs);

    DELETE FROM ENTITY.Foreigners
    WHERE Foreigner_ID = p_Foreigner_ID;
END;
$$;


-- ===============================
-- B.8 - LOG QUERY
-- Serialize per-officer sequence generation using a lock on the
-- System_Users row. Caller must pass a sanitized query template.
-- ===============================
CREATE OR REPLACE PROCEDURE APP_INTERNAL.Log_Query(
    IN p_Staff_ID BIGINT,
    IN p_Executed_SQL_Query TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_Sequence_No INTEGER;
BEGIN
    IF p_Executed_SQL_Query IS NULL
       OR BTRIM(p_Executed_SQL_Query) = '' THEN
        RAISE EXCEPTION 'Query text cannot be empty';
    END IF;

    PERFORM 1
    FROM APP_INTERNAL.System_Users AS AStaff
    WHERE AStaff.Staff_ID = p_Staff_ID
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff_ID % not found', p_Staff_ID;
    END IF;

    SELECT COALESCE(MAX(ALog.Query_Sequence_No), 0) + 1
      INTO v_Sequence_No
    FROM APP_INTERNAL.System_Query_Logs AS ALog
    WHERE ALog.Staff_ID = p_Staff_ID;

    INSERT INTO APP_INTERNAL.System_Query_Logs (
        Staff_ID, Query_Sequence_No, Executed_SQL_Query
    )
    VALUES (p_Staff_ID, v_Sequence_No, p_Executed_SQL_Query);
END;
$$;
