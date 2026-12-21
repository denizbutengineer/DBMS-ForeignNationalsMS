-- ================================================================
-- FNMS 5000 DATASET | PART 07: FUNCTION TESTS (READ ONLY)
-- ================================================================
-- Run AFTER A.1-A.6 functions and after the 10 API_INTERNAL views.
-- No permanent writes / DDL / transaction-control statements here.
-- Expected: all test rows show PASS.
-- NOTE: Older A.2 implementation with GREATEST(x, 0) alone returns
--       ZERO, not NULL, when x is NULL in PostgreSQL.
--       If A2.NULL fails, run 07A_FIX_A2_NULL_SEMANTICS.sql, then rerun.
-- ================================================================

-- 1. Routine inventory; YES is expected for each of the six functions.
SELECT ARequired.Function_Name,
       CASE WHEN to_regprocedure(ARequired.Signature) IS NOT NULL
            THEN 'YES' ELSE 'NO' END AS Installed
FROM (VALUES
 ('A.1 Calculate_Age', 'api_internal.calculate_age(date)'),
 ('A.2 Calculate_Days_Remaining', 'api_internal.calculate_days_remaining(date)'),
 ('A.3 Is_Document_Valid', 'api_internal.is_document_valid(date,character varying)'),
 ('A.4 Is_Permit_Valid', 'api_internal.is_permit_valid(date,date,character varying)'),
 ('A.5 Has_Active_Restriction', 'api_internal.has_active_restriction(bigint)'),
 ('A.6 Validate_Permit_Duration', 'api_internal.validate_permit_duration(date,date,integer)')
) AS ARequired(Function_Name, Signature)
ORDER BY ARequired.Function_Name;

-- 2. Boundary and NULL tests. PostgreSQL BOOLEAN::TEXT displays true/false.
WITH ATests(Test_Name, Actual, Expected) AS (
 VALUES
  ('A1.01 Birthday today -> 0',
    API_INTERNAL.Calculate_Age(CURRENT_DATE)::TEXT, '0'),
  ('A1.02 Born on January 1 twenty years ago -> 20',
    API_INTERNAL.Calculate_Age(MAKE_DATE(EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER - 20, 1, 1))::TEXT, '20'),
  ('A1.03 NULL birthday -> NULL',
    API_INTERNAL.Calculate_Age(NULL::DATE)::TEXT, NULL::TEXT),

  ('A2.01 Ten days left -> 10',
    API_INTERNAL.Calculate_Days_Remaining(CURRENT_DATE + 10)::TEXT, '10'),
  ('A2.02 Today -> 0',
    API_INTERNAL.Calculate_Days_Remaining(CURRENT_DATE)::TEXT, '0'),
  ('A2.03 Yesterday -> 0',
    API_INTERNAL.Calculate_Days_Remaining(CURRENT_DATE - 1)::TEXT, '0'),
  ('A2.04 NULL expiration -> NULL',
    API_INTERNAL.Calculate_Days_Remaining(NULL::DATE)::TEXT, NULL::TEXT),

  ('A3.01 Valid document, future expiry',
    API_INTERNAL.Is_Document_Valid(CURRENT_DATE + 30, 'Valid'::VARCHAR)::TEXT, 'true'),
  ('A3.02 Valid through today',
    API_INTERNAL.Is_Document_Valid(CURRENT_DATE, 'Valid'::VARCHAR)::TEXT, 'true'),
  ('A3.03 Expired yesterday',
    API_INTERNAL.Is_Document_Valid(CURRENT_DATE - 1, 'Valid'::VARCHAR)::TEXT, 'false'),
  ('A3.04 Cancelled document',
    API_INTERNAL.Is_Document_Valid(CURRENT_DATE + 30, 'Cancelled'::VARCHAR)::TEXT, 'false'),
  ('A3.05 NULL expiration',
    API_INTERNAL.Is_Document_Valid(NULL::DATE, 'Valid'::VARCHAR)::TEXT, 'false'),
  ('A3.06 NULL document status',
    API_INTERNAL.Is_Document_Valid(CURRENT_DATE + 30, NULL::VARCHAR)::TEXT, 'false'),

  ('A4.01 Active permit interval',
    API_INTERNAL.Is_Permit_Valid(CURRENT_DATE - 10, CURRENT_DATE + 10, 'Valid'::VARCHAR)::TEXT, 'true'),
  ('A4.02 Permit starts tomorrow',
    API_INTERNAL.Is_Permit_Valid(CURRENT_DATE + 1, CURRENT_DATE + 10, 'Valid'::VARCHAR)::TEXT, 'false'),
  ('A4.03 Permit expired yesterday',
    API_INTERNAL.Is_Permit_Valid(CURRENT_DATE - 10, CURRENT_DATE - 1, 'Valid'::VARCHAR)::TEXT, 'false'),
  ('A4.04 One-day permit valid today',
    API_INTERNAL.Is_Permit_Valid(CURRENT_DATE, CURRENT_DATE, 'Valid'::VARCHAR)::TEXT, 'true'),
  ('A4.05 Cancelled permit',
    API_INTERNAL.Is_Permit_Valid(CURRENT_DATE - 1, CURRENT_DATE + 10, 'Cancelled'::VARCHAR)::TEXT, 'false'),
  ('A4.06 NULL valid-from date',
    API_INTERNAL.Is_Permit_Valid(NULL::DATE, CURRENT_DATE + 10, 'Valid'::VARCHAR)::TEXT, 'false'),

  ('A5.01 Missing foreigner -> no restriction',
    API_INTERNAL.Has_Active_Restriction(-1::BIGINT)::TEXT, 'false'),
  ('A5.02 NULL foreigner -> no restriction',
    API_INTERNAL.Has_Active_Restriction(NULL::BIGINT)::TEXT, 'false'),

  ('A6.01 Exactly 30 inclusive days',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-01', DATE '2026-01-30', 30)::TEXT, 'true'),
  ('A6.02 31 days exceeds 30',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-01', DATE '2026-01-31', 30)::TEXT, 'false'),
  ('A6.03 Reversed interval',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-10', DATE '2026-01-05', 30)::TEXT, 'false'),
  ('A6.04 One-day permit, one day maximum',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-01', DATE '2026-01-01', 1)::TEXT, 'true'),
  ('A6.05 Zero maximum days rejected',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-01', DATE '2026-01-01', 0)::TEXT, 'false'),
  ('A6.06 Negative maximum days rejected',
    API_INTERNAL.Validate_Permit_Duration(DATE '2026-01-01', DATE '2026-01-01', -1)::TEXT, 'false'),
  ('A6.07 NULL input rejected',
    API_INTERNAL.Validate_Permit_Duration(NULL::DATE, DATE '2026-01-01', 10)::TEXT, 'false')
)
SELECT Test_Name, COALESCE(Actual, '<NULL>') AS Actual,
       COALESCE(Expected, '<NULL>') AS Expected,
       CASE WHEN Actual IS NOT DISTINCT FROM Expected THEN 'PASS' ELSE 'FAIL' END AS Result
FROM ATests
ORDER BY Test_Name;

-- 3. Dataset-scale consistency checks against the already validated views.
WITH AChecks(Test_Name, Mismatches) AS (
 SELECT 'A3 vs Travel_Document_Status (all rows)', COUNT(*)
 FROM API_INTERNAL.Travel_Document_Status AS AView
 INNER JOIN ENTITY.Travel_Documents AS ADocument
   ON ADocument.Document_ID = AView.Document_ID
 WHERE AView.Is_Valid IS DISTINCT FROM
       CASE WHEN API_INTERNAL.Is_Document_Valid(
           ADocument.Expiration_Date, ADocument.Document_Status
       ) THEN 1 ELSE 0 END

 UNION ALL
 SELECT 'A4 vs Visa_Permit_Status (all rows)', COUNT(*)
 FROM API_INTERNAL.Visa_Permit_Status AS AView
 INNER JOIN ENTITY.Visas_And_Permits AS APermit
   ON APermit.Visa_Permit_ID = AView.Visa_Permit_ID
 WHERE AView.Is_Valid IS DISTINCT FROM
       CASE WHEN API_INTERNAL.Is_Permit_Valid(
           APermit.Valid_From, APermit.Valid_Until, APermit.Permit_Status
       ) THEN 1 ELSE 0 END

 UNION ALL
 SELECT 'A5 vs Active_Restrictions (all foreigners)', COUNT(*)
 FROM ENTITY.Foreigners AS AForeigner
 WHERE API_INTERNAL.Has_Active_Restriction(AForeigner.Foreigner_ID)
       IS DISTINCT FROM EXISTS (
           SELECT 1
           FROM API_INTERNAL.Active_Restrictions AS ARestriction
           WHERE ARestriction.Foreigner_ID = AForeigner.Foreigner_ID
       )

 UNION ALL
 SELECT 'A6 seeded permit durations within limits', COUNT(*)
 FROM ENTITY.Visas_And_Permits AS APermit
 JOIN RELATION.Categorized AS ACategorized
   ON APermit.Visa_Permit_ID = ACategorized.Visa_Permit_ID
 JOIN ENTITY.Permit_Types AS AType
   ON ACategorized.Type_Name = AType.Type_Name
 WHERE NOT API_INTERNAL.Validate_Permit_Duration(
   APermit.Valid_From, APermit.Valid_Until, AType.Max_Allowed_Days
 )
)
SELECT Test_Name, Mismatches,
       CASE WHEN Mismatches = 0 THEN 'PASS' ELSE 'FAIL' END AS Result
FROM AChecks
ORDER BY Test_Name;

-- END: read-only script.
