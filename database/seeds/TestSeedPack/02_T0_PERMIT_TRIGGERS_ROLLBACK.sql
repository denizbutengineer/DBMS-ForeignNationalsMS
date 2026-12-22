BEGIN;
CREATE TEMP TABLE fnms_test_results (
    test_name TEXT PRIMARY KEY,
    status TEXT NOT NULL,
    detail TEXT NOT NULL
) ON COMMIT DROP;

DO $$
DECLARE
    v_Type_90 TEXT := 'FNMS_T0_90_' || txid_current()::TEXT;
    v_Type_30 TEXT := 'FNMS_T0_30_' || txid_current()::TEXT;
    v_Permit_60 BIGINT;
    v_Permit_91 BIGINT;
BEGIN
    INSERT INTO ENTITY.Permit_Types (Type_Name, Category, Max_Allowed_Days)
    VALUES (v_Type_90, 'Test', 90), (v_Type_30, 'Test', 30);

    INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
    VALUES (DATE '2026-01-01', DATE '2026-03-01', 'Valid')
    RETURNING Visa_Permit_ID INTO v_Permit_60;

    INSERT INTO ENTITY.Visas_And_Permits (Valid_From, Valid_Until, Permit_Status)
    VALUES (DATE '2026-01-01', DATE '2026-04-01', 'Valid')
    RETURNING Visa_Permit_ID INTO v_Permit_91;

    BEGIN
        INSERT INTO RELATION.Categorized (Visa_Permit_ID, Type_Name)
        VALUES (v_Permit_60, v_Type_90);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.01 Valid category assignment', 'PASS', '60 days / maximum 90 days accepted');
    EXCEPTION WHEN OTHERS THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.01 Valid category assignment', 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END;

    BEGIN
        INSERT INTO RELATION.Categorized (Visa_Permit_ID, Type_Name)
        VALUES (v_Permit_91, v_Type_90);
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.02 Excessive category assignment', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN002' AND POSITION('exceeds the maximum duration' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.02 Excessive category assignment', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.02 Excessive category assignment', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE ENTITY.Visas_And_Permits
        SET Valid_Until = DATE '2026-05-01'
        WHERE Visa_Permit_ID = v_Permit_60;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.03 Permit date UPDATE', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN002' AND POSITION('dates exceed the allowed duration' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.03 Permit date UPDATE', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.03 Permit date UPDATE', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE RELATION.Categorized
        SET Type_Name = v_Type_30
        WHERE Visa_Permit_ID = v_Permit_60;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.04 Category change to shorter type', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN002' AND POSITION('exceeds the maximum duration' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.04 Category change to shorter type', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.04 Category change to shorter type', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE ENTITY.Permit_Types
        SET Max_Allowed_Days = 30
        WHERE Type_Name = v_Type_90;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.05 Reduce limit 90 to 30', 'FAIL', 'Violation was accepted');
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = 'FN004' AND POSITION('conflicts with existing permits' IN SQLERRM) > 0 THEN
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.05 Reduce limit 90 to 30', 'PASS', 'Expected trigger exception');
        ELSE
            INSERT INTO pg_temp.fnms_test_results VALUES ('T0.05 Reduce limit 90 to 30', 'FAIL', SQLSTATE || ': ' || SQLERRM);
        END IF;
    END;

    BEGIN
        UPDATE ENTITY.Permit_Types
        SET Max_Allowed_Days = 120
        WHERE Type_Name = v_Type_90;
        IF NOT EXISTS (
            SELECT 1 FROM ENTITY.Permit_Types AS APT
            WHERE APT.Type_Name = v_Type_90 AND APT.Max_Allowed_Days = 120
        ) THEN
            RAISE EXCEPTION 'Expected limit update was not persisted';
        END IF;
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.06 Increase limit 90 to 120', 'PASS', 'Safe limit increase accepted');
    EXCEPTION WHEN OTHERS THEN
        INSERT INTO pg_temp.fnms_test_results VALUES ('T0.06 Increase limit 90 to 120', 'FAIL', SQLSTATE || ': ' || SQLERRM);
    END;

EXCEPTION WHEN OTHERS THEN
    INSERT INTO pg_temp.fnms_test_results VALUES ('T0 fixture setup', 'FAIL', SQLSTATE || ': ' || SQLERRM);
END;
$$;

SELECT test_name, status, detail
FROM pg_temp.fnms_test_results ORDER BY test_name;
SELECT status, COUNT(*) AS test_count
FROM pg_temp.fnms_test_results GROUP BY status ORDER BY status;
ROLLBACK;
