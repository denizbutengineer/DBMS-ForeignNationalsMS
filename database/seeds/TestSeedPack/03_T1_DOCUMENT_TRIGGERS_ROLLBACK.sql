BEGIN;
CREATE TEMP TABLE fnms_test_results (
    test_name TEXT PRIMARY KEY,
    status TEXT NOT NULL,
    detail TEXT NOT NULL
) ON COMMIT DROP;

DO $$
DECLARE
    v_F1 BIGINT;
    v_F2 BIGINT;
    v_D1 BIGINT;
    v_D2 BIGINT;
    v_TR1 BIGINT;
    v_TR2 BIGINT;
BEGIN
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_T1', 'OWNER') RETURNING Foreigner_ID INTO v_F1;
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_T1', 'OTHER') RETURNING Foreigner_ID INTO v_F2;

    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_D1_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D1;
    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_D2_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D2;

    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID)
    VALUES (v_D1, v_F1), (v_D2, v_F2);

    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border')
    RETURNING Travel_Record_ID INTO v_TR1;
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border')
    RETURNING Travel_Record_ID INTO v_TR2;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR1, v_F1), (v_TR2, v_F1);

    BEGIN
        INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
        VALUES (v_TR1, v_D1);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.01 Owner document accepted', 'PASS', 'Correct owner/document relationship accepted');
    EXCEPTION WHEN OTHERS THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.01 Owner document accepted', 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END;

    BEGIN
        INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
        VALUES (v_TR2, v_D2);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.02 Wrong owner document rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN005' AND POSITION('does not belong to the foreigner' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.02 Wrong owner document rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.02 Wrong owner document rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        DELETE FROM RELATION.Has_Travel_Document
        WHERE Document_ID = v_D1;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.03 DELETE used document ownership rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN006' AND POSITION('referenced by existing travel records' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.03 DELETE used document ownership rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.03 DELETE used document ownership rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE RELATION.Has_Travel_Document
        SET Foreigner_ID = v_F2
        WHERE Document_ID = v_D1;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.04 UPDATE owner of used document rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN006' AND POSITION('Cannot change ownership of document' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.04 UPDATE owner of used document rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.04 UPDATE owner of used document rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        DELETE FROM RELATION.Has_Travel_Record
        WHERE Travel_Record_ID = v_TR1;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.05 DELETE used travel ownership rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN006' AND POSITION('has an associated travel document' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.05 DELETE used travel ownership rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.05 DELETE used travel ownership rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE RELATION.Has_Travel_Record
        SET Foreigner_ID = v_F2
        WHERE Travel_Record_ID = v_TR1;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T1.06 UPDATE used travel owner rejected', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN006' AND POSITION('Cannot change the owner of travel record' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.06 UPDATE used travel owner rejected', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T1.06 UPDATE used travel owner rejected', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('T1 fixture setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail
FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count
FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
