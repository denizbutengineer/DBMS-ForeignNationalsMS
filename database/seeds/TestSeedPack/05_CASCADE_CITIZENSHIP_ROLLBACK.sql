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
    v_TR BIGINT;
    v_VP BIGINT;
    v_R BIGINT := -(txid_current()::BIGINT * 10 + 1);
    v_Staff BIGINT;
    v_ExtraLeft BOOLEAN := FALSE;
BEGIN
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_CASCADE', 'PARENT') RETURNING Foreigner_ID INTO v_F;
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'CASCADE_STAFF', 'Border Police', 'NOT_A_LOGIN_CREDENTIAL')
    RETURNING Staff_ID INTO v_Staff;
    INSERT INTO ENTITY.Residencies (Foreigner_ID, Valid_From, Address)
    VALUES (v_F, CURRENT_DATE, 'FNMS Test Residence');
    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_C_D_' || txid_current()::TEXT, 'Passport', CURRENT_DATE, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D;
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID)
    VALUES (v_D, v_F);
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border')
    RETURNING Travel_Record_ID INTO v_TR;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR, v_F);
    INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
    VALUES (CURRENT_DATE, CURRENT_DATE + 20, 'Valid')
    RETURNING Visa_Permit_ID INTO v_VP;
    INSERT INTO RELATION.Has_Visa_Or_Permit (Visa_Permit_ID, Foreigner_ID)
    VALUES (v_VP, v_F);
    INSERT INTO ENTITY.Restrictions (Restriction_Decision_No, Restriction_Code, Imposed_Date)
    VALUES (v_R, 'FNMS_TEST', CURRENT_DATE);
    INSERT INTO RELATION.Subjected_To (Restriction_Decision_No, Foreigner_ID)
    VALUES (v_R, v_F);
    INSERT INTO RELATION.Updates (Staff_ID, Foreigner_ID)
    VALUES (v_Staff, v_F);

    IF to_regclass('entity.foreigner_extra_information') IS NOT NULL THEN
        EXECUTE 'INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Marital_Status) VALUES ($1, $2)'
        USING v_F, 'Single';
    END IF;

    DELETE FROM ENTITY.Foreigners WHERE Foreigner_ID = v_F;

    IF EXISTS (SELECT 1 FROM ENTITY.Foreigners AS AF WHERE AF.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM ENTITY.Residencies AS AR WHERE AR.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM RELATION.Has_Travel_Document AS AHTD WHERE AHTD.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM RELATION.Has_Travel_Record AS AHTR WHERE AHTR.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM RELATION.Has_Visa_Or_Permit AS AHVP WHERE AHVP.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM RELATION.Subjected_To AS AST WHERE AST.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM RELATION.Updates AS AU WHERE AU.Foreigner_ID = v_F)
    THEN
        RAISE EXCEPTION 'Dependent foreigner rows remain after parent deletion';
    END IF;

    IF to_regclass('entity.foreigner_extra_information') IS NOT NULL THEN
        EXECUTE 'SELECT EXISTS (SELECT 1 FROM ENTITY.Foreigner_Extra_Information WHERE Foreigner_ID = $1)'
        INTO v_ExtraLeft USING v_F;
        IF v_ExtraLeft THEN
            RAISE EXCEPTION 'Extra Information row survived parent deletion';
        END IF;
    END IF;

    INSERT INTO pg_temp.fnms_test_results
    VALUES ('D.01 Direct foreigner ON DELETE CASCADE', 'PASS', 'Six direct dependent paths removed');
EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results
    VALUES ('D.01 Direct foreigner ON DELETE CASCADE', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

DO $$
DECLARE
    v_F BIGINT;
    v_D BIGINT;
    v_TR BIGINT;
    v_VP BIGINT;
    v_R BIGINT := -(txid_current()::BIGINT * 10 + 2);
    v_Staff BIGINT;
    v_Type TEXT := 'FNMS_B7_' || txid_current()::TEXT;
    v_ExtraLeft BOOLEAN := FALSE;
BEGIN
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_B7', 'CITIZENSHIP') RETURNING Foreigner_ID INTO v_F;
    INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Role, Password_Hash)
    VALUES ('FNMS', 'B7_STAFF', 'Border Police', 'NOT_A_LOGIN_CREDENTIAL')
    RETURNING Staff_ID INTO v_Staff;
    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES ('FNMS_B7_D_' || txid_current()::TEXT, 'Passport', CURRENT_DATE - 30, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid')
    RETURNING Document_ID INTO v_D;
    INSERT INTO RELATION.Has_Travel_Document (Document_ID, Foreigner_ID)
    VALUES (v_D, v_F);
    INSERT INTO ENTITY.Travel_Records (Entry_Date_Time, Entered_Border_Line)
    VALUES (CURRENT_TIMESTAMP, 'FNMS Entry Border')
    RETURNING Travel_Record_ID INTO v_TR;
    INSERT INTO RELATION.Has_Travel_Record (Travel_Record_ID, Foreigner_ID)
    VALUES (v_TR, v_F);
    INSERT INTO RELATION.Used_In_Travel (Travel_Record_ID, Document_ID)
    VALUES (v_TR, v_D);
    INSERT INTO RELATION.Records_Entry (Travel_Record_ID, Staff_ID)
    VALUES (v_TR, v_Staff);
    UPDATE ENTITY.Travel_Records
    SET Exit_Date_Time = CURRENT_TIMESTAMP + INTERVAL '2 hours',
        Exit_Border_Line = 'FNMS Exit Border'
    WHERE Travel_Record_ID = v_TR;
    INSERT INTO RELATION.Records_Exit (Travel_Record_ID, Staff_ID)
    VALUES (v_TR, v_Staff);

    INSERT INTO ENTITY.Permit_Types (Type_Name, Category, Max_Allowed_Days)
    VALUES (v_Type, 'Test', 365);
    INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
    VALUES (CURRENT_DATE, CURRENT_DATE + 29, 'Valid')
    RETURNING Visa_Permit_ID INTO v_VP;
    INSERT INTO RELATION.Has_Visa_Or_Permit (Visa_Permit_ID, Foreigner_ID)
    VALUES (v_VP, v_F);
    INSERT INTO RELATION.Categorized (Visa_Permit_ID, Type_Name)
    VALUES (v_VP, v_Type);
    INSERT INTO ENTITY.Residencies (Foreigner_ID, Valid_From, Address)
    VALUES (v_F, CURRENT_DATE, 'FNMS B7 Residence');
    INSERT INTO ENTITY.Restrictions (Restriction_Decision_No, Restriction_Code, Imposed_Date)
    VALUES (v_R, 'FNMS_TEST', CURRENT_DATE);
    INSERT INTO RELATION.Subjected_To (Restriction_Decision_No, Foreigner_ID)
    VALUES (v_R, v_F);
    INSERT INTO RELATION.Updates (Staff_ID, Foreigner_ID)
    VALUES (v_Staff, v_F);

    IF to_regclass('entity.foreigner_extra_information') IS NOT NULL THEN
        EXECUTE 'INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Marital_Status) VALUES ($1, $2)'
        USING v_F, 'Single';
    END IF;

    BEGIN
        CALL API_INTERNAL.Process_Citizenship_Transition(v_F, FALSE);
        INSERT INTO pg_temp.fnms_test_results
        VALUES ('D.02 B7 confirmation guard', 'FAIL', 'FALSE confirmation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN002' AND POSITION('explicit TRUE confirmation' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results
            VALUES ('D.02 B7 confirmation guard', 'PASS', 'Unsafe call rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results
            VALUES ('D.02 B7 confirmation guard', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    CALL API_INTERNAL.Process_Citizenship_Transition(v_F, TRUE);

    IF EXISTS (SELECT 1 FROM ENTITY.Foreigners AS AF WHERE AF.Foreigner_ID = v_F)
       OR EXISTS (SELECT 1 FROM ENTITY.Travel_Records AS ATR WHERE ATR.Travel_Record_ID = v_TR)
       OR EXISTS (SELECT 1 FROM ENTITY.Travel_Documents AS ATD WHERE ATD.Document_ID = v_D)
       OR EXISTS (SELECT 1 FROM ENTITY.Visas_And_Permits AS AVP WHERE AVP.Visa_Permit_ID = v_VP)
       OR EXISTS (SELECT 1 FROM ENTITY.Restrictions AS AR WHERE AR.Restriction_Decision_No = v_R)
       OR EXISTS (SELECT 1 FROM RELATION.Records_Entry AS ARE WHERE ARE.Travel_Record_ID = v_TR)
       OR EXISTS (SELECT 1 FROM RELATION.Records_Exit AS ARX WHERE ARX.Travel_Record_ID = v_TR)
       OR EXISTS (SELECT 1 FROM RELATION.Used_In_Travel AS AUT WHERE AUT.Travel_Record_ID = v_TR)
    THEN
        RAISE EXCEPTION 'Citizenship transition left foreigner or dependent entities behind';
    END IF;

    IF to_regclass('entity.foreigner_extra_information') IS NOT NULL THEN
        EXECUTE 'SELECT EXISTS (SELECT 1 FROM ENTITY.Foreigner_Extra_Information WHERE Foreigner_ID = $1)'
        INTO v_ExtraLeft USING v_F;
        IF v_ExtraLeft THEN
            RAISE EXCEPTION 'B7 left supplementary data behind';
        END IF;
    END IF;

    INSERT INTO pg_temp.fnms_test_results
    VALUES ('D.03 B7 complete citizenship transition', 'PASS', 'Child and owned entity records removed');
EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results
    VALUES ('D.03 B7 complete citizenship transition', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
