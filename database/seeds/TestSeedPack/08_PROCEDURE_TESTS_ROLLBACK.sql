-- ===================================================================
-- FNMS 5000 DATASET | PART 08: PROCEDURE TESTS (ALWAYS ROLLED BACK)
-- ===================================================================
-- PRECONDITIONS:
--   * Seed data 01-04 installed, the 10 views and functions A.1-A.6
--     already installed, and procedures B.1-B.8 installed.
--   * Use a dedicated DbGate SQL connection; EXECUTE THE WHOLE FILE.
--   * These are database-side tests, NOT API / authentication tests.
-- SAFETY:
--   * An explicit BEGIN ... ROLLBACK covers the entire suite.
--   * Each successful modifying CALL is ALSO rolled back immediately
--     via a caught deliberate exception in a PL/pgSQL subtransaction.
--   * B.7 really invokes the destructive citizenship routine, but its
--     changes are undone before the test reports PASS/FAIL.
--   * PostgreSQL IDENTITY/SEQUENCE increments are NOT transactional.
--     New rows are rolled back, but gaps in sequence numbers MAY remain.
--   * Run only on an isolated TEST database (do NOT run on production).
--   * If a client stops executing the script halfway, run ROLLBACK;
--     on the SAME connection before issuing other changes.
-- RESULTS: PASS = assertion succeeded; FAIL = check/error; SKIP = no
-- eligible seed row was found for that case. See result table at end.
-- ===================================================================

BEGIN;

CREATE TEMP TABLE fnms_procedure_test_results (
    Test_Name TEXT PRIMARY KEY,
    Result TEXT NOT NULL,
    Details TEXT NOT NULL
) ON COMMIT DROP;

-- B.1 Positive: change office address, verify and force rollback.
DO $$
DECLARE
    v_Office_ID BIGINT;
BEGIN
    SELECT MIN(AOffice.Office_ID) INTO v_Office_ID FROM ENTITY.Offices AS AOffice;
    IF v_Office_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B1.01 Update Office Address','SKIP','No office in seed');
    ELSE
        BEGIN
            CALL API_INTERNAL.Update_Office_Address(v_Office_ID, 'FNMS_TEST_ADDRESS'::VARCHAR(100));
            IF NOT EXISTS (
                SELECT 1 FROM ENTITY.Offices AS AOffice
                WHERE AOffice.Office_ID = v_Office_ID AND AOffice.Address = 'FNMS_TEST_ADDRESS'
            ) THEN
                RAISE EXCEPTION 'Office address was not updated';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B1.01 Update Office Address','PASS','UPDATE verified; change reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B1.01 Update Office Address','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.2 Positive: assign known staff to a previously unassigned appointment.
DO $$
DECLARE
    v_Appointment_ID BIGINT;
    v_Staff_ID BIGINT;
BEGIN
    SELECT MIN(AAppointment.Appointment_ID) INTO v_Appointment_ID
    FROM ENTITY.Appointments AS AAppointment WHERE AAppointment.Staff_ID IS NULL;
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    IF v_Appointment_ID IS NULL OR v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.01 Assign Appointment Staff','SKIP','Needs an unassigned appointment and a staff member');
    ELSE
        BEGIN
            CALL API_INTERNAL.Assign_Appointment_Staff(v_Appointment_ID, v_Staff_ID);
            IF NOT EXISTS (
                SELECT 1 FROM ENTITY.Appointments AS AAppointment
                WHERE AAppointment.Appointment_ID = v_Appointment_ID
                  AND AAppointment.Staff_ID = v_Staff_ID
            ) THEN
                RAISE EXCEPTION 'Staff assignment was not saved';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.01 Assign Appointment Staff','PASS','Assignment verified; change reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.01 Assign Appointment Staff','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.3 Positive: create appointment, inspect INOUT-generated ID.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
    v_Office_ID BIGINT;
    v_Created_ID BIGINT := NULL;
BEGIN
    SELECT MIN(AForeigner.Foreigner_ID) INTO v_Foreigner_ID FROM ENTITY.Foreigners AS AForeigner;
    SELECT MIN(AOffice.Office_ID) INTO v_Office_ID FROM ENTITY.Offices AS AOffice;
    IF v_Foreigner_ID IS NULL OR v_Office_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B3.01 Create Appointment','SKIP','Needs foreigner and office');
    ELSE
        BEGIN
            CALL API_INTERNAL.Create_Appointment(
                v_Foreigner_ID, NULL::BIGINT, v_Office_ID,
                CURRENT_TIMESTAMP + INTERVAL '7 days',
                'FNMS_TEST_APPOINTMENT'::VARCHAR(100), 'Scheduled'::VARCHAR(30),
                v_Created_ID
            );
            IF v_Created_ID IS NULL OR NOT EXISTS (
                SELECT 1 FROM ENTITY.Appointments AS AAppointment
                WHERE AAppointment.Appointment_ID = v_Created_ID
                  AND AAppointment.Foreigner_ID = v_Foreigner_ID
                  AND AAppointment.Office_ID = v_Office_ID
                  AND AAppointment.Staff_ID IS NULL
            ) THEN
                RAISE EXCEPTION 'Created appointment ID/row mismatch';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B3.01 Create Appointment','PASS','INOUT ID and inserted row verified; reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B3.01 Create Appointment','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.4 Positive: issue 3-day permit and verify both relationship tables.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
    v_Type_Name VARCHAR(100);
    v_Created_ID BIGINT := NULL;
BEGIN
    SELECT MIN(AForeigner.Foreigner_ID) INTO v_Foreigner_ID FROM ENTITY.Foreigners AS AForeigner;
    SELECT AType.Type_Name INTO v_Type_Name FROM ENTITY.Permit_Types AS AType
    WHERE AType.Max_Allowed_Days >= 3 ORDER BY AType.Type_Name LIMIT 1;
    IF v_Foreigner_ID IS NULL OR v_Type_Name IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.01 Issue Visa Permit','SKIP','Needs foreigner and permit type with >=3 max days');
    ELSE
        BEGIN
            CALL API_INTERNAL.Issue_Visa_Permit(
                v_Foreigner_ID, v_Type_Name, CURRENT_DATE, CURRENT_DATE + 2, v_Created_ID
            );
            IF v_Created_ID IS NULL
               OR NOT EXISTS (
                   SELECT 1 FROM ENTITY.Visas_And_Permits AS APermit
                   WHERE APermit.Visa_Permit_ID = v_Created_ID
                     AND APermit.Valid_From = CURRENT_DATE
                     AND APermit.Valid_Until = CURRENT_DATE + 2
                     AND APermit.Permit_Status = 'Valid'
               )
               OR NOT EXISTS (
                   SELECT 1 FROM RELATION.Has_Visa_Or_Permit AS ALink
                   WHERE ALink.Visa_Permit_ID = v_Created_ID
                     AND ALink.Foreigner_ID = v_Foreigner_ID
               )
               OR NOT EXISTS (
                   SELECT 1 FROM RELATION.Categorized AS ACategory
                   WHERE ACategory.Visa_Permit_ID = v_Created_ID
                     AND ACategory.Type_Name = v_Type_Name
               ) THEN
                RAISE EXCEPTION 'Permit or dependent relationship was not inserted';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.01 Issue Visa Permit','PASS','Permit and both links verified; reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.01 Issue Visa Permit','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.5 Positive: find a valid document owner without active restriction
-- or an open official journey, then register a new official entry.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
    v_Document_ID BIGINT;
    v_Staff_ID BIGINT;
    v_Created_ID BIGINT := NULL;
BEGIN
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    SELECT AHasDocument.Foreigner_ID, ADocument.Document_ID
      INTO v_Foreigner_ID, v_Document_ID
    FROM RELATION.Has_Travel_Document AS AHasDocument
    JOIN ENTITY.Travel_Documents AS ADocument
      ON ADocument.Document_ID = AHasDocument.Document_ID
    WHERE ADocument.Document_Status = 'Valid'
      AND ADocument.Expiration_Date >= CURRENT_DATE
      AND (ADocument.Issued_Date IS NULL OR ADocument.Issued_Date <= CURRENT_DATE)
      AND NOT EXISTS (
          SELECT 1 FROM RELATION.Subjected_To AS ALink
          JOIN ENTITY.Restrictions AS ARestriction
            ON ALink.Restriction_Decision_No = ARestriction.Restriction_Decision_No
          WHERE ALink.Foreigner_ID = AHasDocument.Foreigner_ID
            AND ARestriction.Imposed_Date <= CURRENT_DATE
            AND (ARestriction.Expiry_Date IS NULL OR ARestriction.Expiry_Date >= CURRENT_DATE)
      )
      AND NOT EXISTS (
          SELECT 1 FROM RELATION.Has_Travel_Record AS AHistory
          JOIN RELATION.Records_Entry AS AEntry
            ON AHistory.Travel_Record_ID = AEntry.Travel_Record_ID
          LEFT JOIN RELATION.Records_Exit AS AExit
            ON AExit.Travel_Record_ID = AEntry.Travel_Record_ID
          WHERE AHistory.Foreigner_ID = AHasDocument.Foreigner_ID
            AND AExit.Travel_Record_ID IS NULL
      )
    ORDER BY AHasDocument.Foreigner_ID, ADocument.Document_ID
    LIMIT 1;

    IF v_Foreigner_ID IS NULL OR v_Document_ID IS NULL OR v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.01 Register Border Entry','SKIP','No eligible person/document/officer in seed');
    ELSE
        BEGIN
            CALL API_INTERNAL.Register_Border_Entry(
                v_Foreigner_ID, v_Document_ID, v_Staff_ID,
                CURRENT_TIMESTAMP, 'FNMS_TEST_ENTRY_GATE'::VARCHAR(100), v_Created_ID
            );
            IF v_Created_ID IS NULL
               OR NOT EXISTS (
                   SELECT 1 FROM ENTITY.Travel_Records AS ATravel
                   WHERE ATravel.Travel_Record_ID = v_Created_ID
                     AND ATravel.Exit_Date_Time IS NULL
               )
               OR NOT EXISTS (
                   SELECT 1 FROM RELATION.Has_Travel_Record AS ALink
                   WHERE ALink.Travel_Record_ID = v_Created_ID
                     AND ALink.Foreigner_ID = v_Foreigner_ID
               )
               OR NOT EXISTS (
                   SELECT 1 FROM RELATION.Used_In_Travel AS AUsed
                   WHERE AUsed.Travel_Record_ID = v_Created_ID
                     AND AUsed.Document_ID = v_Document_ID
               )
               OR NOT EXISTS (
                   SELECT 1 FROM RELATION.Records_Entry AS AEntry
                   WHERE AEntry.Travel_Record_ID = v_Created_ID
                     AND AEntry.Staff_ID = v_Staff_ID
               ) THEN
                RAISE EXCEPTION 'Border entry and relationship rows are inconsistent';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.01 Register Border Entry','PASS','Entry and three links verified; reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.01 Register Border Entry','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.6 Positive: close a genuine open official travel cycle.
DO $$
DECLARE
    v_Travel_Record_ID BIGINT;
    v_Entry_Time TIMESTAMPTZ;
    v_Exit_Time TIMESTAMPTZ;
    v_Staff_ID BIGINT;
BEGIN
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    SELECT ATravel.Travel_Record_ID, ATravel.Entry_Date_Time
      INTO v_Travel_Record_ID, v_Entry_Time
    FROM ENTITY.Travel_Records AS ATravel
    JOIN RELATION.Records_Entry AS AEntry
      ON AEntry.Travel_Record_ID = ATravel.Travel_Record_ID
    LEFT JOIN RELATION.Records_Exit AS AExit
      ON AExit.Travel_Record_ID = ATravel.Travel_Record_ID
    WHERE AExit.Travel_Record_ID IS NULL AND ATravel.Exit_Date_Time IS NULL
    ORDER BY ATravel.Travel_Record_ID
    LIMIT 1;

    IF v_Travel_Record_ID IS NULL OR v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.01 Register Border Exit','SKIP','No open official journey or officer');
    ELSE
        v_Exit_Time := GREATEST(CURRENT_TIMESTAMP, v_Entry_Time + INTERVAL '1 hour');
        BEGIN
            CALL API_INTERNAL.Register_Border_Exit(
                v_Travel_Record_ID, v_Staff_ID, v_Exit_Time,
                'FNMS_TEST_EXIT_GATE'::VARCHAR(100)
            );
            IF NOT EXISTS (
                SELECT 1 FROM ENTITY.Travel_Records AS ATravel
                WHERE ATravel.Travel_Record_ID = v_Travel_Record_ID
                  AND ATravel.Exit_Date_Time = v_Exit_Time
                  AND ATravel.Exit_Border_Line = 'FNMS_TEST_EXIT_GATE'
            ) OR NOT EXISTS (
                SELECT 1 FROM RELATION.Records_Exit AS AExit
                WHERE AExit.Travel_Record_ID = v_Travel_Record_ID
                  AND AExit.Staff_ID = v_Staff_ID
            ) THEN
                RAISE EXCEPTION 'Exit record or exit relationship missing';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.01 Register Border Exit','PASS','Exit timestamp and official link verified; reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.01 Register Border Exit','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.7 Positive, destructive operation under TWO layers of rollback.
-- The explicit transaction at file scope plus the caught exception
-- within this DO block ensure deletion does NOT persist.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
BEGIN
    SELECT AForeigner.Foreigner_ID INTO v_Foreigner_ID
    FROM ENTITY.Foreigners AS AForeigner
    WHERE EXISTS (
        SELECT 1 FROM RELATION.Has_Travel_Record AS ALink
        WHERE ALink.Foreigner_ID = AForeigner.Foreigner_ID
    )
      AND EXISTS (
        SELECT 1 FROM RELATION.Has_Travel_Document AS ALink
        WHERE ALink.Foreigner_ID = AForeigner.Foreigner_ID
    )
    ORDER BY AForeigner.Foreigner_ID
    LIMIT 1;

    IF v_Foreigner_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.01 Citizenship Transition','SKIP','No suitable foreigner with linked records');
    ELSE
        BEGIN
            CALL API_INTERNAL.Process_Citizenship_Transition(v_Foreigner_ID, TRUE);
            IF EXISTS (
                SELECT 1 FROM ENTITY.Foreigners AS AForeigner
                WHERE AForeigner.Foreigner_ID = v_Foreigner_ID
            ) OR EXISTS (
                SELECT 1 FROM RELATION.Has_Travel_Record AS ALink
                WHERE ALink.Foreigner_ID = v_Foreigner_ID
            ) OR EXISTS (
                SELECT 1 FROM RELATION.Has_Travel_Document AS ALink
                WHERE ALink.Foreigner_ID = v_Foreigner_ID
            ) OR EXISTS (
                SELECT 1 FROM ENTITY.Appointments AS AAppointment
                WHERE AAppointment.Foreigner_ID = v_Foreigner_ID
            ) OR EXISTS (
                SELECT 1 FROM ENTITY.Residencies AS AResidency
                WHERE AResidency.Foreigner_ID = v_Foreigner_ID
            ) THEN
                RAISE EXCEPTION 'Foreigner or dependent rows remain after transition';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.01 Citizenship Transition','PASS','Deletion verified INSIDE subtransaction, then reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.01 Citizenship Transition','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.8 Positive: two audit calls create consecutive sequence numbers.
DO $$
DECLARE
    v_Staff_ID BIGINT;
    v_Before INTEGER;
BEGIN
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    IF v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.01 Query Logging','SKIP','No seeded staff');
    ELSE
        SELECT COALESCE(MAX(ALog.Query_Sequence_No), 0) INTO v_Before
        FROM APP_INTERNAL.System_Query_Logs AS ALog
        WHERE ALog.Staff_ID = v_Staff_ID;
        BEGIN
            CALL APP_INTERNAL.Log_Query(v_Staff_ID, 'SELECT 1 /* FNMS_TEST */'::TEXT);
            CALL APP_INTERNAL.Log_Query(v_Staff_ID, 'SELECT 2 /* FNMS_TEST */'::TEXT);
            IF (
                SELECT COUNT(*) FROM APP_INTERNAL.System_Query_Logs AS ALog
                WHERE ALog.Staff_ID = v_Staff_ID
                  AND (
                    (ALog.Query_Sequence_No = v_Before + 1
                      AND ALog.Executed_SQL_Query = 'SELECT 1 /* FNMS_TEST */')
                    OR
                    (ALog.Query_Sequence_No = v_Before + 2
                      AND ALog.Executed_SQL_Query = 'SELECT 2 /* FNMS_TEST */')
                  )
                  AND ALog.Execution_Timestamp IS NOT NULL
            ) <> 2 THEN
                RAISE EXCEPTION 'Log rows/sequences/timestamps do not match';
            END IF;
            RAISE EXCEPTION '__FNMS_TEST_ROLLBACK__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__FNMS_TEST_ROLLBACK__' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.01 Query Logging','PASS','Two consecutive log rows verified; reverted');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.01 Query Logging','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- NEGATIVE TESTS: ensure invalid requests raise an exception.
-- B.2 must reject NULL staff ID.
DO $$
DECLARE v_Appointment_ID BIGINT;
BEGIN
    SELECT MIN(AAppointment.Appointment_ID) INTO v_Appointment_ID
    FROM ENTITY.Appointments AS AAppointment;
    IF v_Appointment_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.02 Reject NULL Staff','SKIP','No appointment');
    ELSE
        BEGIN
            CALL API_INTERNAL.Assign_Appointment_Staff(v_Appointment_ID, NULL::BIGINT);
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM LIKE 'Staff_ID cannot be NULL%' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.02 Reject NULL Staff','PASS','Expected exception raised');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B2.02 Reject NULL Staff','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.4 must reject an interval exceeding type's maximum.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
    v_Type_Name VARCHAR(100);
    v_Max_Days INTEGER;
    v_Created_ID BIGINT := NULL;
BEGIN
    SELECT MIN(AForeigner.Foreigner_ID) INTO v_Foreigner_ID FROM ENTITY.Foreigners AS AForeigner;
    SELECT AType.Type_Name, AType.Max_Allowed_Days INTO v_Type_Name, v_Max_Days
    FROM ENTITY.Permit_Types AS AType WHERE AType.Max_Allowed_Days > 0
    ORDER BY AType.Type_Name LIMIT 1;
    IF v_Foreigner_ID IS NULL OR v_Type_Name IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.02 Reject Too-Long Permit','SKIP','No person/permit type');
    ELSE
        BEGIN
            CALL API_INTERNAL.Issue_Visa_Permit(
                v_Foreigner_ID, v_Type_Name, CURRENT_DATE,
                CURRENT_DATE + v_Max_Days, v_Created_ID
            );
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM LIKE 'Permit dates exceed allowed duration%' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.02 Reject Too-Long Permit','PASS','Excess duration rejected');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B4.02 Reject Too-Long Permit','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.5 must reject an unknown travel document.
DO $$
DECLARE
    v_Foreigner_ID BIGINT;
    v_Staff_ID BIGINT;
    v_Created_ID BIGINT := NULL;
BEGIN
    SELECT MIN(AForeigner.Foreigner_ID) INTO v_Foreigner_ID FROM ENTITY.Foreigners AS AForeigner;
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    IF v_Foreigner_ID IS NULL OR v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.02 Reject Unknown Document','SKIP','No person/officer');
    ELSE
        BEGIN
            CALL API_INTERNAL.Register_Border_Entry(
                v_Foreigner_ID, -1::BIGINT, v_Staff_ID,
                CURRENT_TIMESTAMP, 'FNMS_TEST_GATE'::VARCHAR(100), v_Created_ID
            );
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM LIKE 'Document % is not valid for foreigner%' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.02 Reject Unknown Document','PASS','Unknown document rejected');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B5.02 Reject Unknown Document','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.6 must reject exit timestamp before entry timestamp.
DO $$
DECLARE
    v_Travel_Record_ID BIGINT;
    v_Entry_Time TIMESTAMPTZ;
    v_Staff_ID BIGINT;
BEGIN
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    SELECT ATravel.Travel_Record_ID, ATravel.Entry_Date_Time
      INTO v_Travel_Record_ID, v_Entry_Time
    FROM ENTITY.Travel_Records AS ATravel
    INNER JOIN RELATION.Records_Entry AS AEntry
      ON ATravel.Travel_Record_ID = AEntry.Travel_Record_ID
    LEFT JOIN RELATION.Records_Exit AS AExit
      ON ATravel.Travel_Record_ID = AExit.Travel_Record_ID
    WHERE ATravel.Exit_Date_Time IS NULL AND AExit.Travel_Record_ID IS NULL
    ORDER BY ATravel.Travel_Record_ID LIMIT 1;
    IF v_Travel_Record_ID IS NULL OR v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.02 Reject Exit Before Entry','SKIP','No open travel/officer');
    ELSE
        BEGIN
            CALL API_INTERNAL.Register_Border_Exit(
                v_Travel_Record_ID, v_Staff_ID, v_Entry_Time - INTERVAL '1 hour',
                'FNMS_TEST_GATE'::VARCHAR(100)
            );
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = 'Exit time cannot be earlier than entry time' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.02 Reject Exit Before Entry','PASS','Chronological validation enforced');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B6.02 Reject Exit Before Entry','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.7 must reject a citizenship transition without explicit consent.
DO $$
DECLARE v_Foreigner_ID BIGINT;
BEGIN
    SELECT MIN(AForeigner.Foreigner_ID) INTO v_Foreigner_ID FROM ENTITY.Foreigners AS AForeigner;
    IF v_Foreigner_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.02 Reject Missing Consent','SKIP','No foreigner');
    ELSE
        BEGIN
            CALL API_INTERNAL.Process_Citizenship_Transition(v_Foreigner_ID, FALSE);
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM LIKE 'Permanent deletion requires explicit TRUE confirmation%' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.02 Reject Missing Consent','PASS','Explicit confirmation enforced');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B7.02 Reject Missing Consent','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- B.8 must refuse empty audit text.
DO $$
DECLARE v_Staff_ID BIGINT;
BEGIN
    SELECT MIN(AStaff.Staff_ID) INTO v_Staff_ID FROM APP_INTERNAL.System_Users AS AStaff;
    IF v_Staff_ID IS NULL THEN
        INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.02 Reject Empty Audit Text','SKIP','No staff');
    ELSE
        BEGIN
            CALL APP_INTERNAL.Log_Query(v_Staff_ID, ' '::TEXT);
            RAISE EXCEPTION '__FNMS_UNEXPECTED_SUCCESS__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = 'Query text cannot be empty' THEN
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.02 Reject Empty Audit Text','PASS','Blank audit text rejected');
            ELSE
                INSERT INTO pg_temp.fnms_procedure_test_results VALUES ('B8.02 Reject Empty Audit Text','FAIL',SQLSTATE || ': ' || SQLERRM);
            END IF;
        END;
    END IF;
END;
$$;

-- Final results must be inspected before ROLLBACK removes the temp table.
SELECT Test_Name, Result, Details
FROM pg_temp.fnms_procedure_test_results
ORDER BY Test_Name;

SELECT
    COUNT(*) FILTER (WHERE Result = 'PASS') AS Passed,
    COUNT(*) FILTER (WHERE Result = 'FAIL') AS Failed,
    COUNT(*) FILTER (WHERE Result = 'SKIP') AS Skipped,
    COUNT(*) AS Total,
    CASE WHEN COUNT(*) FILTER (WHERE Result = 'FAIL') = 0
              AND COUNT(*) FILTER (WHERE Result = 'SKIP') = 0
         THEN 'PASS' ELSE 'REVIEW' END AS Suite_Status
FROM pg_temp.fnms_procedure_test_results;

-- NEVER replace with COMMIT. The test suite intentionally leaves no rows.
ROLLBACK;
-- END of Part 08.
