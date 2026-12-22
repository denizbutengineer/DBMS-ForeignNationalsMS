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
BEGIN
    IF to_regclass('entity.foreigner_extra_information') IS NULL THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.1 Extra Information table', 'FAIL', 'Table is not installed');
        RETURN;
    END IF;

    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_TEST', 'EXTRA_1') RETURNING Foreigner_ID INTO v_F1;
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_TEST', 'EXTRA_2') RETURNING Foreigner_ID INTO v_F2;
    INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Foreign_National_ID, Marital_Status)
    VALUES (v_F1, 'FN_' || txid_current()::TEXT, 'Single');
    INSERT INTO pg_temp.fnms_test_results VALUES ('K.1 Extra Information positive', 'PASS', 'Valid supplementary record accepted');

    BEGIN
        INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Marital_Status)
        VALUES (v_F1, 'Married');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.2 Extra shared PK', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23505' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.2 Extra shared PK', 'PASS', 'Duplicate Foreigner_ID rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.2 Extra shared PK', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Foreign_National_ID)
        VALUES (v_F2, 'FN_' || txid_current()::TEXT);
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.3 Extra unique national ID', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23505' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.3 Extra unique national ID', 'PASS', 'Duplicate national ID rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.3 Extra unique national ID', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Marital_Status)
        VALUES (v_F2, 'NOT_A_VALID_STATUS');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.4 Extra marital status', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.4 Extra marital status', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.4 Extra marital status', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Foreign_National_ID)
        VALUES (v_F2, '   ');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.5 Extra blank national ID', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.5 Extra blank national ID', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.5 Extra blank national ID', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Foreigner_Extra_Information (Foreigner_ID, Marital_Status)
        VALUES (-999999999::BIGINT, 'Single');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.6 Extra foreign key', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23503' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.6 Extra foreign key', 'PASS', 'Nonexistent parent rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.6 Extra foreign key', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('K.1 Extra Information setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

DO $$
DECLARE
    v_F BIGINT;
    v_DocumentSerial TEXT := 'FNMS_TST_' || txid_current()::TEXT;
BEGIN
    INSERT INTO ENTITY.Foreigners (First_Name, Last_Name)
    VALUES ('FNMS_TEST', 'CONSTRAINTS') RETURNING Foreigner_ID INTO v_F;

    INSERT INTO ENTITY.Travel_Documents
        (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
    VALUES (v_DocumentSerial, 'Passport', CURRENT_DATE, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid');

    BEGIN
        INSERT INTO ENTITY.Travel_Documents
            (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
        VALUES (v_DocumentSerial, 'Passport', CURRENT_DATE, CURRENT_DATE + 365, 'FNMS Test Country', 'Valid');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.7 Document country+serial unique', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23505' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.7 Document country+serial unique', 'PASS', 'Composite duplicate rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.7 Document country+serial unique', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Travel_Documents
            (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
        VALUES ('FNMS_NULL_' || txid_current()::TEXT, 'Passport', CURRENT_DATE, CURRENT_DATE + 365, NULL, 'Valid');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.8 Document issued country required', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23502' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.8 Document issued country required', 'PASS', 'NULL country rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.8 Document issued country required', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Travel_Documents
            (Serial_Number, Document_Type, Issued_Date, Expiration_Date, Issued_Country, Document_Status)
        VALUES ('FNMS_STATUS_' || txid_current()::TEXT, 'Passport', CURRENT_DATE, CURRENT_DATE + 365, 'FNMS Test Country', 'FAKE_STATUS');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.9 Document status domain', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.9 Document status domain', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.9 Document status domain', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Travel_Records
            (Entry_Date_Time, Entered_Border_Line, Exit_Date_Time)
        VALUES (CURRENT_TIMESTAMP, 'FNMS Test Border', CURRENT_TIMESTAMP + INTERVAL '1 hour');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.10 Travel exit pair', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.10 Travel exit pair', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.10 Travel exit pair', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Travel_Records
            (Entry_Date_Time, Entered_Border_Line)
        VALUES (CURRENT_TIMESTAMP, '   ');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.11 Travel blank entry border', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.11 Travel blank entry border', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.11 Travel blank entry border', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
        VALUES (CURRENT_DATE, NULL, 'Valid');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.12 Permit end required', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23502' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.12 Permit end required', 'PASS', 'NULL expiry rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.12 Permit end required', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
        VALUES (CURRENT_DATE, CURRENT_DATE + 1, NULL);
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.13 Permit status required', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23502' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.13 Permit status required', 'PASS', 'NULL status rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.13 Permit status required', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
        VALUES (CURRENT_DATE, CURRENT_DATE + 1, 'FAKE_STATUS');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.14 Permit status domain', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.14 Permit status domain', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.14 Permit status domain', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Permit_Types (Type_Name, Category, Max_Allowed_Days)
        VALUES ('FNMS_TST_NULL_' || txid_current()::TEXT, 'Test', NULL);
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.15 Permit type maximum required', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23502' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.15 Permit type maximum required', 'PASS', 'NULL duration limit rejected');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.15 Permit type maximum required', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Restrictions
            (Restriction_Decision_No, Restriction_Code, Imposed_Date)
        VALUES (-txid_current()::BIGINT, '  ', CURRENT_DATE);
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.16 Restriction blank code', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.16 Restriction blank code', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.16 Restriction blank code', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        INSERT INTO ENTITY.Residencies (Foreigner_ID, Valid_From, Address)
        VALUES (v_F, CURRENT_DATE, '   ');
        INSERT INTO pg_temp.fnms_test_results VALUES ('K.17 Residency blank address', 'FAIL', 'Invalid data accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '23514' THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.17 Residency blank address', 'PASS', 'Expected constraint violation');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('K.17 Residency blank address', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('K.7-K.17 setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
