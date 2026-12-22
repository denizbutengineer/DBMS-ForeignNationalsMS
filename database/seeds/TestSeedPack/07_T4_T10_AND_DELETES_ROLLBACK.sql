BEGIN;
CREATE TEMP TABLE fnms_test_results (
    test_name TEXT PRIMARY KEY,
    status TEXT NOT NULL,
    detail TEXT NOT NULL
) ON COMMIT DROP;

-- Helpers: each check runs in its own subtransaction
CREATE FUNCTION pg_temp.expect_ok(p_Name TEXT, p_Sql TEXT)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE p_Sql;
    INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'PASS', 'Accepted as expected');
EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

CREATE FUNCTION pg_temp.expect_error(p_Name TEXT, p_Sql TEXT, p_State TEXT, p_Fragment TEXT)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE p_Sql;
    INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'FAIL', 'Violation was accepted');
EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = p_State AND POSITION(p_Fragment IN SQLERRM) > 0 THEN
        INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'PASS', 'Expected ' || p_State);
    ELSE
        INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END IF;
END;
$$;

CREATE FUNCTION pg_temp.expect_true(p_Name TEXT, p_Sql TEXT)
RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    v_Result BOOLEAN;
BEGIN
    EXECUTE p_Sql INTO v_Result;
    INSERT INTO pg_temp.fnms_test_results
    VALUES (p_Name, CASE WHEN v_Result THEN 'PASS' ELSE 'FAIL' END, 'Check returned ' || COALESCE(v_Result::TEXT, 'NULL'));
EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES (p_Name, 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

DO $$
DECLARE
    v_F BIGINT;
    v_F2 BIGINT;
    v_D BIGINT;
    v_D2 BIGINT;
    v_D3 BIGINT;
    v_Official BIGINT;
    v_Border BIGINT;
    v_Migration BIGINT;
    v_Admin BIGINT;
    v_TR BIGINT;
    v_TR2 BIGINT;
    v_P BIGINT;
BEGIN
    -- Fixtures
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'T_OFFICIAL', 'Official', 'NOT_A_LOGIN_CREDENTIAL') RETURNING Staff_ID INTO v_Official;
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'T_BORDER', 'Border Police', 'NOT_A_LOGIN_CREDENTIAL') RETURNING Staff_ID INTO v_Border;
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'T_MIGRATION', 'Migration Officer', 'NOT_A_LOGIN_CREDENTIAL') RETURNING Staff_ID INTO v_Migration;
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'T_ADMIN', 'Admin', 'NOT_A_LOGIN_CREDENTIAL') RETURNING Staff_ID INTO v_Admin;

    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name, Date_Of_Birth)
    VALUES ('FNMS_T7', 'BANNED', DATE '1990-01-01') RETURNING Foreigner_ID INTO v_F;
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name, Date_Of_Birth)
    VALUES ('FNMS_T7', 'TRAVELLER', DATE '1990-01-01') RETURNING Foreigner_ID INTO v_F2;

    INSERT INTO ENTITY.Travel_Documents (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_T7_A_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D;
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID) VALUES (v_D, v_F);
    INSERT INTO ENTITY.Travel_Documents (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_T7_B_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D2;
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID) VALUES (v_D2, v_F2);

    INSERT INTO ENTITY.Restrictions VALUES (99000001, 'V-T7', 'FNMS test restriction', CURRENT_DATE - 10, CURRENT_DATE + 10);
    INSERT INTO RELATION.Subjected_To (Restriction_Decision_No, Foreigner_ID) VALUES (99000001, v_F);


    -- T.4 ENTRY RESTRICTION
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border') RETURNING Travel_Record_ID INTO v_TR;
    PERFORM pg_temp.expect_error('T4.01 Entry inside restriction rejected',
        format('INSERT INTO RELATION.Has_Travel_Record VALUES (%s, %s)', v_TR, v_F),
        'FN003', 'active entry restriction');

    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP + INTERVAL '15 days', 'FNMS Test Border') RETURNING Travel_Record_ID INTO v_TR;
    PERFORM pg_temp.expect_ok('T4.02 Entry after restriction accepted',
        format('INSERT INTO RELATION.Has_Travel_Record VALUES (%s, %s)', v_TR, v_F));
    PERFORM pg_temp.expect_error('T4.03 Entry date moved into restriction rejected',
        format('UPDATE ENTITY.Travel_Records SET Entry_Date_Time = CURRENT_TIMESTAMP WHERE Travel_Record_ID = %s', v_TR),
        'FN003', 'active entry restriction');


    -- T.5 EXPIRATION STATUS
    INSERT INTO ENTITY.Travel_Documents (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_T7_C_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 400, CURRENT_DATE - 1, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D3;
    PERFORM pg_temp.expect_true('T5.01 Past Valid document stored as Expired',
        format('SELECT Document_Status = ''Expired'' FROM ENTITY.Travel_Documents WHERE Document_ID = %s', v_D3));
    UPDATE ENTITY.Travel_Documents SET Expiration_Date = CURRENT_DATE + 100 WHERE Document_ID = v_D3;
    PERFORM pg_temp.expect_true('T5.02 Renewed document becomes Valid',
        format('SELECT Document_Status = ''Valid'' FROM ENTITY.Travel_Documents WHERE Document_ID = %s', v_D3));
    UPDATE ENTITY.Travel_Documents SET Document_Status = 'Cancelled' WHERE Document_ID = v_D3;
    UPDATE ENTITY.Travel_Documents SET Expiration_Date = CURRENT_DATE + 200 WHERE Document_ID = v_D3;
    PERFORM pg_temp.expect_true('T5.03 Cancelled document is not revived',
        format('SELECT Document_Status = ''Cancelled'' FROM ENTITY.Travel_Documents WHERE Document_ID = %s', v_D3));
    INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
    VALUES (CURRENT_DATE - 30, CURRENT_DATE - 1, 'Valid') RETURNING Visa_Permit_ID INTO v_P;
    PERFORM pg_temp.expect_true('T5.04 Past Valid permit stored as Expired',
        format('SELECT Permit_Status = ''Expired'' FROM ENTITY.Visas_And_Permits WHERE Visa_Permit_ID = %s', v_P));


    -- T.6 UPDATE TRACKING
    PERFORM set_config('fnms.staff_id', v_Migration::TEXT, TRUE);
    UPDATE ENTITY.Foreigners SET Nationality = 'FNMS Test' WHERE Foreigner_ID = v_F2;
    PERFORM set_config('fnms.staff_id', '', TRUE);
    PERFORM pg_temp.expect_true('T6.01 Officer update recorded in Updates',
        format('SELECT EXISTS (SELECT 1 FROM RELATION.Updates WHERE Staff_ID = %s AND Foreigner_ID = %s)', v_Migration, v_F2));
    UPDATE ENTITY.Foreigners SET Nationality = 'FNMS Test 2' WHERE Foreigner_ID = v_F2;
    PERFORM pg_temp.expect_true('T6.02 Update without staff context not recorded',
        format('SELECT COUNT(*) = 1 FROM RELATION.Updates WHERE Foreigner_ID = %s', v_F2));


    -- T.7 APPEND-ONLY QUERY LOG
    CALL APP_INTERNAL.Log_Query(v_Admin, 'SELECT 1');
    PERFORM pg_temp.expect_error('T7.01 Query log UPDATE rejected',
        format('UPDATE APP_INTERNAL.System_Query_Logs SET Executed_SQL_Query = ''x'' WHERE Staff_ID = %s', v_Admin),
        'FN006', 'append-only');
    PERFORM pg_temp.expect_error('T7.02 Query log DELETE rejected',
        format('DELETE FROM APP_INTERNAL.System_Query_Logs WHERE Staff_ID = %s', v_Admin),
        'FN006', 'append-only');
    PERFORM pg_temp.expect_error('T7.03 Query log TRUNCATE rejected',
        'TRUNCATE APP_INTERNAL.System_Query_Logs', 'FN006', 'append-only');


    -- T.8 ROLE AUTHORIZATION
    PERFORM set_config('fnms.staff_id', v_Official::TEXT, TRUE);
    PERFORM pg_temp.expect_ok('T8.01 Official can update a foreigner',
        format('UPDATE ENTITY.Foreigners SET Nationality = ''FNMS Official'' WHERE Foreigner_ID = %s', v_F2));
    PERFORM pg_temp.expect_error('T8.02 Official cannot create a restriction',
        'INSERT INTO ENTITY.Restrictions VALUES (99000002, ''V-T7'', ''t'', CURRENT_DATE, NULL)',
        'FN007', 'not allowed');
    PERFORM pg_temp.expect_error('T8.03 Official cannot delete a document (B.10)',
        format('CALL API_INTERNAL.Delete_Travel_Document(%s)', v_D3), 'FN007', 'not allowed');
    PERFORM set_config('fnms.staff_id', v_Border::TEXT, TRUE);
    PERFORM pg_temp.expect_error('T8.04 Border Police cannot issue a permit',
        'INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status) VALUES (CURRENT_DATE, CURRENT_DATE + 5, ''Valid'')',
        'FN007', 'not allowed');
    PERFORM set_config('fnms.staff_id', v_Migration::TEXT, TRUE);
    PERFORM pg_temp.expect_ok('T8.05 Migration Officer can create a restriction',
        'INSERT INTO ENTITY.Restrictions VALUES (99000003, ''V-T7'', ''t'', CURRENT_DATE, NULL)');
    PERFORM set_config('fnms.staff_id', '', TRUE);
    PERFORM pg_temp.expect_ok('T8.06 No staff context (DBA session) is not restricted',
        'INSERT INTO ENTITY.Restrictions VALUES (99000004, ''V-T7'', ''t'', CURRENT_DATE, NULL)');


    -- T.9 EXIT CONSISTENCY (deferred; forced with SET CONSTRAINTS IMMEDIATE)
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP - INTERVAL '2 hours', 'FNMS Test Border') RETURNING Travel_Record_ID INTO v_TR2;
    INSERT INTO RELATION.Has_Travel_Record VALUES (v_TR2, v_F2);
    INSERT INTO RELATION.Used_In_Travel VALUES (v_TR2, v_D2);
    INSERT INTO RELATION.Records_Entry VALUES (v_TR2, v_Border);
    PERFORM pg_temp.expect_error('T9.01 Exit fields without official exit rejected',
        format('UPDATE ENTITY.Travel_Records SET Exit_Date_Time = CURRENT_TIMESTAMP, Exit_Border_Line = ''FNMS Exit'' WHERE Travel_Record_ID = %s; SET CONSTRAINTS ALL IMMEDIATE', v_TR2),
        'FN004', 'without an official exit');
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM pg_temp.expect_ok('T9.02 Exit fields with official exit accepted',
        format('UPDATE ENTITY.Travel_Records SET Exit_Date_Time = CURRENT_TIMESTAMP, Exit_Border_Line = ''FNMS Exit'' WHERE Travel_Record_ID = %s; INSERT INTO RELATION.Records_Exit VALUES (%s, %s); SET CONSTRAINTS ALL IMMEDIATE', v_TR2, v_TR2, v_Border));
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM pg_temp.expect_error('T9.03 Removing official exit rejected',
        format('DELETE FROM RELATION.Records_Exit WHERE Travel_Record_ID = %s; SET CONSTRAINTS ALL IMMEDIATE', v_TR2),
        'FN004', 'without an official exit');
    SET CONSTRAINTS ALL DEFERRED;


    -- T.10 DATE OF BIRTH
    PERFORM pg_temp.expect_error('T10.01 Future date of birth rejected',
        format('UPDATE ENTITY.Foreigners SET Date_Of_Birth = CURRENT_DATE + 1 WHERE Foreigner_ID = %s', v_F2),
        'FN002', 'cannot be in the future');
    PERFORM pg_temp.expect_error('T10.02 Date of birth before 1900 rejected',
        format('UPDATE ENTITY.Foreigners SET Date_Of_Birth = DATE ''1899-12-31'' WHERE Foreigner_ID = %s', v_F2),
        'FN002', 'before 1900');


    -- B.10 - B.13 DELETE PROCEDURES (as Admin)
    PERFORM set_config('fnms.staff_id', v_Admin::TEXT, TRUE);
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID) VALUES (v_D3, v_F2);
    PERFORM pg_temp.expect_ok('B10.01 Unused document deleted', format('CALL API_INTERNAL.Delete_Travel_Document(%s)', v_D3));
    PERFORM pg_temp.expect_true('B10.02 Document and ownership row removed',
        format('SELECT NOT EXISTS (SELECT 1 FROM ENTITY.Travel_Documents WHERE Document_ID = %1$s) AND NOT EXISTS (SELECT 1 FROM RELATION.Has_Travel_Document WHERE Document_ID = %1$s)', v_D3));
    PERFORM pg_temp.expect_error('B10.03 Document used in travel protected',
        format('CALL API_INTERNAL.Delete_Travel_Document(%s)', v_D2), 'FN006', 'referenced by existing travel records');

    v_P := NULL;
    CALL API_INTERNAL.Issue_Visa_Permit(v_F2, 'Tourist Visa', CURRENT_DATE, CURRENT_DATE + 10, v_P);
    PERFORM pg_temp.expect_ok('B11.01 Permit deleted', format('CALL API_INTERNAL.Delete_Visa_Permit(%s)', v_P));
    PERFORM pg_temp.expect_true('B11.02 Permit category and owner rows removed',
        format('SELECT NOT EXISTS (SELECT 1 FROM RELATION.Categorized WHERE Visa_Permit_ID = %1$s) AND NOT EXISTS (SELECT 1 FROM RELATION.Has_Visa_Or_Permit WHERE Visa_Permit_ID = %1$s)', v_P));

    PERFORM pg_temp.expect_ok('B12.01 Restriction deleted with subject row', 'CALL API_INTERNAL.Delete_Restriction(99000001)');

    INSERT INTO ENTITY.Residencies (Foreigner_ID, Valid_From, Address) VALUES (v_F2, CURRENT_DATE, 'FNMS Test Address');
    PERFORM pg_temp.expect_ok('B13.01 Residency deleted',
        format('CALL API_INTERNAL.Delete_Residency(%s, CURRENT_DATE)', v_F2));
    PERFORM pg_temp.expect_error('B13.02 Missing residency reported',
        format('CALL API_INTERNAL.Delete_Residency(%s, CURRENT_DATE)', v_F2), 'FN001', 'not found');
    PERFORM set_config('fnms.staff_id', '', TRUE);


    -- K.6 ROLE LIST
    PERFORM pg_temp.expect_error('K.20 Unknown system role rejected',
        'INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash) VALUES (''FNMS'', ''T'', ''Officer'', ''x'')',
        '23514', 'chk_system_user_role');

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('T7 fixture setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail
FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count
FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
