BEGIN;
CREATE TEMP TABLE fnms_test_results (
    test_name TEXT PRIMARY KEY,
    status TEXT NOT NULL,
    detail TEXT NOT NULL
) ON COMMIT DROP;

DO $$
DECLARE
    v_F BIGINT;
    v_D BIGINT;
    v_Staff BIGINT;
    v_TR1 BIGINT;
    v_TR2 BIGINT;
    v_TR3 BIGINT;
    v_TR4 BIGINT;
BEGIN
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_T2', 'BORDER') RETURNING Foreigner_ID INTO v_F;
    INSERT INTO APP_INTERNAL.System_Users
        (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'TEST_OFFICER', 'Border Police', 'NOT_A_LOGIN_CREDENTIAL')
    RETURNING Staff_ID INTO v_Staff;
    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_T2_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D;
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID)
    VALUES (v_D, v_F);
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border') RETURNING Travel_Record_ID INTO v_TR1;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR1, v_F);
    INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
    VALUES (v_TR1, v_D);

    BEGIN
        INSERT INTO RELATION.Records_Entry (Travel_Record_ID, Staff_ID)
        VALUES (v_TR1, v_Staff);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.01 Valid official entry', 'PASS', 'Entry with owner and document accepted');
    EXCEPTION WHEN OTHERS THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.01 Valid official entry', 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END;

    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Second Border') RETURNING Travel_Record_ID INTO v_TR2;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR2, v_F);
    INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
    VALUES (v_TR2, v_D);

    BEGIN
        INSERT INTO RELATION.Records_Entry (Travel_Record_ID, Staff_ID)
        VALUES (v_TR2, v_Staff);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.02 Second open entry rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN004' AND POSITION('already has an active travel record' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.02 Second open entry rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.02 Second open entry rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE ENTITY.Travel_Records
        SET Exit_Date_Time = CURRENT_TIMESTAMP + INTERVAL '1 hour',
            Exit_Border_Line = 'FNMS Exit Border'
        WHERE Travel_Record_ID = v_TR1;
        INSERT INTO RELATION.Records_Exit (Travel_Record_ID, Staff_ID)
        VALUES (v_TR1, v_Staff);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.03 Valid official exit', 'PASS', 'Exit after valid entry accepted');
    EXCEPTION WHEN OTHERS THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.03 Valid official exit', 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END;

    BEGIN
        DELETE FROM RELATION.Records_Entry
        WHERE Travel_Record_ID = v_TR1;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.04 Cannot delete entry with exit', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN006' AND POSITION('Cannot delete entry with an existing exit' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.04 Cannot delete entry with exit', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.04 Cannot delete entry with exit', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    INSERT INTO ENTITY.Travel_Records
        (Entry_Date_Time, Entered_Border_Line, Exit_Date_Time, Exit_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border', CURRENT_TIMESTAMP + INTERVAL '1 hour', 'FNMS Exit Border')
    RETURNING Travel_Record_ID INTO v_TR3;

    BEGIN
        INSERT INTO RELATION.Records_Exit (Travel_Record_ID, Staff_ID)
        VALUES (v_TR3, v_Staff);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.05 Exit without official entry rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN004' AND POSITION('Cannot register exit without official entry' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.05 Exit without official entry rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.05 Exit without official entry rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border') RETURNING Travel_Record_ID INTO v_TR4;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR4, v_F);
    INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
    VALUES (v_TR4, v_D);
    INSERT INTO RELATION.Records_Entry (Travel_Record_ID, Staff_ID)
    VALUES (v_TR4, v_Staff);

    BEGIN
        INSERT INTO RELATION.Records_Exit (Travel_Record_ID, Staff_ID)
        VALUES (v_TR4, v_Staff);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T2.06 Exit without date/line rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN002' AND POSITION('incomplete exit information' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.06 Exit without date/line rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T2.06 Exit without date/line rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('T2 fixture setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail
FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count
FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
