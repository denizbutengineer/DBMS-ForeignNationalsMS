-- ============================================
-- Q.8 - OVERSTAY CANDIDATES
-- ============================================
-- Foreigners currently in the country without a valid visa or permit today.
--   psql -d fnms -f database/queries/overstay_candidates.sql

\set ON_ERROR_STOP on

SELECT
    APresent.Foreigner_ID,
    APresent.First_Name,
    APresent.Last_Name,
    APresent.Nationality,
    APresent.Entry_Date_Time,
    APresent.Entered_Border_Line,
    CURRENT_DATE - APresent.Entry_Date_Time::DATE AS Days_Inside,
    (
        SELECT MAX(APermit.Valid_Until)
        FROM API_INTERNAL.Visa_Permit_Status AS APermit
        WHERE APermit.Foreigner_ID = APresent.Foreigner_ID
    ) AS Last_Permit_Valid_Until
FROM API_INTERNAL.Currently_Present_Foreigners AS APresent
WHERE NOT EXISTS (
    SELECT 1
    FROM API_INTERNAL.Visa_Permit_Status AS APermit
    WHERE APermit.Foreigner_ID = APresent.Foreigner_ID
      AND APermit.Is_Valid = 1
)
ORDER BY Days_Inside DESC;
