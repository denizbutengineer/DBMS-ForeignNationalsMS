-- ==============================================================
-- FNMS 5000 DATASET | PART 06: VIEW TESTS (READ ONLY)
-- ==============================================================
-- Run after: 00 (optional destructive reset), 01, 02, 03, 04, 05
-- AND after creating all 10 API_INTERNAL views.
-- PostgreSQL / DbGate. This script does not modify any database data.
-- Results: PASS / FAIL. Expected mismatches = 0 in section C.
-- Unlike seed tests, these queries ACTUALLY READ each API_INTERNAL view.
-- Note: date-dependent flags are checked using CURRENT_DATE, not
-- hard-coded seed dates, so tests remain valid on later dates.
-- ==============================================================

-- A. PRE-FLIGHT: each required view must be present (10 rows; all YES).
SELECT
    ARequired.View_Name,
    CASE WHEN to_regclass('api_internal.' || ARequired.View_Name) IS NOT NULL
         THEN 'YES' ELSE 'NO' END AS Exists_In_Database
FROM (
    VALUES
        ('foreigner_summary'),
        ('currently_present_foreigners'),
        ('foreigner_travel_history'),
        ('travel_document_status'),
        ('visa_permit_status'),
        ('active_restrictions'),
        ('residency_status'),
        ('appointment_overview'),
        ('border_checkpoint_overview'),
        ('operational_statistics')
) AS ARequired(View_Name)
ORDER BY ARequired.View_Name;

-- B. ALL 10 VIEWS: expected and actual row counts.
-- Each actual COUNT(*) executes the real view. All 10 should PASS.
WITH ACounts AS (
    SELECT '01 Foreigner_Summary' AS Test_Name,
           (SELECT COUNT(*) FROM ENTITY.Foreigners) AS Expected,
           (SELECT COUNT(*) FROM API_INTERNAL.Foreigner_Summary) AS Actual
    UNION ALL
    SELECT '02 Currently_Present_Foreigners',
           (SELECT COUNT(*)
            FROM RELATION.Records_Entry AS AEntry
            JOIN RELATION.Has_Travel_Record AS AHasTravel
                ON AHasTravel.Travel_Record_ID = AEntry.Travel_Record_ID
            JOIN ENTITY.Foreigners AS AForeigner
                ON AForeigner.Foreigner_ID = AHasTravel.Foreigner_ID
            JOIN ENTITY.Travel_Records AS ATravel
                ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID
            WHERE NOT EXISTS (
                SELECT 1 FROM RELATION.Records_Exit AS AExit
                WHERE AExit.Travel_Record_ID = AEntry.Travel_Record_ID
            )),
           (SELECT COUNT(*) FROM API_INTERNAL.Currently_Present_Foreigners)
    UNION ALL
    SELECT '03 Foreigner_Travel_History',
           (SELECT COUNT(*)
            FROM ENTITY.Foreigners AS AForeigner
            JOIN RELATION.Has_Travel_Record AS AHasTravel
                ON AForeigner.Foreigner_ID = AHasTravel.Foreigner_ID
            JOIN ENTITY.Travel_Records AS ATravel
                ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID),
           (SELECT COUNT(*) FROM API_INTERNAL.Foreigner_Travel_History)
    UNION ALL
    SELECT '04 Travel_Document_Status',
           (SELECT COUNT(*)
            FROM ENTITY.Foreigners AS AForeigner
            JOIN RELATION.Has_Travel_Document AS AHasDocument
                ON AForeigner.Foreigner_ID = AHasDocument.Foreigner_ID
            JOIN ENTITY.Travel_Documents AS ADocument
                ON ADocument.Document_ID = AHasDocument.Document_ID),
           (SELECT COUNT(*) FROM API_INTERNAL.Travel_Document_Status)
    UNION ALL
    SELECT '05 Visa_Permit_Status',
           (SELECT COUNT(*)
            FROM ENTITY.Foreigners AS AForeigner
            JOIN RELATION.Has_Visa_Or_Permit AS AHasPermit
                ON AForeigner.Foreigner_ID = AHasPermit.Foreigner_ID
            JOIN ENTITY.Visas_And_Permits AS APermit
                ON AHasPermit.Visa_Permit_ID = APermit.Visa_Permit_ID
            JOIN RELATION.Categorized AS ACategorized
                ON ACategorized.Visa_Permit_ID = APermit.Visa_Permit_ID
            JOIN ENTITY.Permit_Types AS AType
                ON ACategorized.Type_Name = AType.Type_Name),
           (SELECT COUNT(*) FROM API_INTERNAL.Visa_Permit_Status)
    UNION ALL
    SELECT '06 Active_Restrictions',
           (SELECT COUNT(*)
            FROM ENTITY.Foreigners AS AForeigner
            JOIN RELATION.Subjected_To AS ASubjected
                ON ASubjected.Foreigner_ID = AForeigner.Foreigner_ID
            JOIN ENTITY.Restrictions AS ARestriction
                ON ARestriction.Restriction_Decision_No = ASubjected.Restriction_Decision_No
            WHERE ARestriction.Imposed_Date <= CURRENT_DATE
              AND (ARestriction.Expiry_Date IS NULL
                   OR ARestriction.Expiry_Date >= CURRENT_DATE)),
           (SELECT COUNT(*) FROM API_INTERNAL.Active_Restrictions)
    UNION ALL
    SELECT '07 Residency_Status',
           (SELECT COUNT(*)
            FROM ENTITY.Foreigners AS AForeigner
            LEFT JOIN ENTITY.Residencies AS AResidency
                ON AResidency.Foreigner_ID = AForeigner.Foreigner_ID),
           (SELECT COUNT(*) FROM API_INTERNAL.Residency_Status)
    UNION ALL
    SELECT '08 Appointment_Overview',
           (SELECT COUNT(*)
            FROM ENTITY.Appointments AS AAppointment
            JOIN ENTITY.Foreigners AS AForeigner
                ON AAppointment.Foreigner_ID = AForeigner.Foreigner_ID
            JOIN ENTITY.Offices AS AOffice
                ON AAppointment.Office_ID = AOffice.Office_ID
            LEFT JOIN APP_INTERNAL.System_Users AS AStaff
                ON AAppointment.Staff_ID = AStaff.Staff_ID),
           (SELECT COUNT(*) FROM API_INTERNAL.Appointment_Overview)
    UNION ALL
    SELECT '09 Border_Checkpoint_Overview',
           (SELECT COUNT(*) FROM ENTITY.Foreigners),
           (SELECT COUNT(*) FROM API_INTERNAL.Border_Checkpoint_Overview)
    UNION ALL
    SELECT '10 Operational_Statistics',
           1::BIGINT,
           (SELECT COUNT(*) FROM API_INTERNAL.Operational_Statistics)
)
SELECT Test_Name, Expected, Actual,
       CASE WHEN Expected = Actual THEN 'PASS' ELSE 'FAIL' END AS Result
FROM ACounts
ORDER BY Test_Name;

-- C. SEMANTIC TESTS: mismatches should ALL equal 0.
-- EXCEPT ALL detects missing, extra and duplicate rows; IS DISTINCT FROM
-- checks calculated fields safely even when NULL is involved.
WITH AChecks AS (
    -- Foreigner summary should faithfully expose core profile columns.
    SELECT '01 Summary identity data' AS Test_Name,
           (SELECT COUNT(*) FROM (
                (SELECT Foreigner_ID, First_Name, Last_Name, Nationality
                 FROM API_INTERNAL.Foreigner_Summary
                 EXCEPT ALL
                 SELECT Foreigner_ID, First_Name, Last_Name, Nationality
                 FROM ENTITY.Foreigners)
                UNION ALL
                (SELECT Foreigner_ID, First_Name, Last_Name, Nationality
                 FROM ENTITY.Foreigners
                 EXCEPT ALL
                 SELECT Foreigner_ID, First_Name, Last_Name, Nationality
                 FROM API_INTERNAL.Foreigner_Summary)
           ) AS ADifference) AS Mismatches
    UNION ALL
    -- Authoritative official entries with no official exit (including details).
    SELECT '02 Present official entries',
           (SELECT COUNT(*) FROM (
               (SELECT Foreigner_ID, First_Name, Last_Name, Nationality,
                       Entry_Date_Time, Entered_Border_Line
                FROM API_INTERNAL.Currently_Present_Foreigners
                EXCEPT ALL
                SELECT AForeigner.Foreigner_ID, AForeigner.First_Name,
                       AForeigner.Last_Name, AForeigner.Nationality,
                       ATravel.Entry_Date_Time, ATravel.Entered_Border_Line
                FROM ENTITY.Foreigners AS AForeigner
                JOIN RELATION.Has_Travel_Record AS AHasTravel
                    ON AForeigner.Foreigner_ID = AHasTravel.Foreigner_ID
                JOIN RELATION.Records_Entry AS AEntry
                    ON AEntry.Travel_Record_ID = AHasTravel.Travel_Record_ID
                JOIN ENTITY.Travel_Records AS ATravel
                    ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID
                WHERE NOT EXISTS (
                    SELECT 1 FROM RELATION.Records_Exit AS AExit
                    WHERE AExit.Travel_Record_ID = AEntry.Travel_Record_ID
                ))
               UNION ALL
               (SELECT AForeigner.Foreigner_ID, AForeigner.First_Name,
                       AForeigner.Last_Name, AForeigner.Nationality,
                       ATravel.Entry_Date_Time, ATravel.Entered_Border_Line
                FROM ENTITY.Foreigners AS AForeigner
                JOIN RELATION.Has_Travel_Record AS AHasTravel
                    ON AForeigner.Foreigner_ID = AHasTravel.Foreigner_ID
                JOIN RELATION.Records_Entry AS AEntry
                    ON AEntry.Travel_Record_ID = AHasTravel.Travel_Record_ID
                JOIN ENTITY.Travel_Records AS ATravel
                    ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID
                WHERE NOT EXISTS (
                    SELECT 1 FROM RELATION.Records_Exit AS AExit
                    WHERE AExit.Travel_Record_ID = AEntry.Travel_Record_ID
                )
                EXCEPT ALL
                SELECT Foreigner_ID, First_Name, Last_Name, Nationality,
                       Entry_Date_Time, Entered_Border_Line
                FROM API_INTERNAL.Currently_Present_Foreigners)
           ) AS ADifference)
    UNION ALL
    -- History must include every linked journey, even those with NULL exit.
    SELECT '03 Travel history coverage',
           (SELECT COUNT(*) FROM (
               (SELECT Foreigner_ID, Travel_Record_ID, Entry_Date_Time, Exit_Date_Time
                FROM API_INTERNAL.Foreigner_Travel_History
                EXCEPT ALL
                SELECT AHasTravel.Foreigner_ID, ATravel.Travel_Record_ID,
                       ATravel.Entry_Date_Time, ATravel.Exit_Date_Time
                FROM RELATION.Has_Travel_Record AS AHasTravel
                JOIN ENTITY.Travel_Records AS ATravel
                    ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID)
               UNION ALL
               (SELECT AHasTravel.Foreigner_ID, ATravel.Travel_Record_ID,
                       ATravel.Entry_Date_Time, ATravel.Exit_Date_Time
                FROM RELATION.Has_Travel_Record AS AHasTravel
                JOIN ENTITY.Travel_Records AS ATravel
                    ON ATravel.Travel_Record_ID = AHasTravel.Travel_Record_ID
                EXCEPT ALL
                SELECT Foreigner_ID, Travel_Record_ID, Entry_Date_Time, Exit_Date_Time
                FROM API_INTERNAL.Foreigner_Travel_History)
           ) AS ADifference)
    UNION ALL
    SELECT '04 Document validity calculation',
           (SELECT COUNT(*)
            FROM API_INTERNAL.Travel_Document_Status AS AView
            JOIN ENTITY.Travel_Documents AS ADocument
                ON AView.Document_ID = ADocument.Document_ID
            WHERE AView.Is_Valid IS DISTINCT FROM
                CASE WHEN ADocument.Expiration_Date >= CURRENT_DATE
                       AND ADocument.Document_Status = 'Valid'
                     THEN 1 ELSE 0 END)
    UNION ALL
    SELECT '05 Permit validity calculation',
           (SELECT COUNT(*)
            FROM API_INTERNAL.Visa_Permit_Status AS AView
            JOIN ENTITY.Visas_And_Permits AS APermit
                ON AView.Visa_Permit_ID = APermit.Visa_Permit_ID
            WHERE AView.Is_Valid IS DISTINCT FROM
                CASE WHEN APermit.Valid_From <= CURRENT_DATE
                       AND APermit.Valid_Until >= CURRENT_DATE
                       AND APermit.Permit_Status = 'Valid'
                     THEN 1 ELSE 0 END)
    UNION ALL
    -- Active restriction matches the dated and indefinite business rule.
    SELECT '06 Active restriction eligibility',
           (SELECT COUNT(*) FROM (
               (SELECT Foreigner_ID, Restriction_Decision_No
                FROM API_INTERNAL.Active_Restrictions
                EXCEPT ALL
                SELECT ASubjected.Foreigner_ID, ARestriction.Restriction_Decision_No
                FROM RELATION.Subjected_To AS ASubjected
                JOIN ENTITY.Restrictions AS ARestriction
                    ON ASubjected.Restriction_Decision_No = ARestriction.Restriction_Decision_No
                WHERE ARestriction.Imposed_Date <= CURRENT_DATE
                  AND (ARestriction.Expiry_Date IS NULL
                       OR ARestriction.Expiry_Date >= CURRENT_DATE))
               UNION ALL
               (SELECT ASubjected.Foreigner_ID, ARestriction.Restriction_Decision_No
                FROM RELATION.Subjected_To AS ASubjected
                JOIN ENTITY.Restrictions AS ARestriction
                    ON ASubjected.Restriction_Decision_No = ARestriction.Restriction_Decision_No
                WHERE ARestriction.Imposed_Date <= CURRENT_DATE
                  AND (ARestriction.Expiry_Date IS NULL
                       OR ARestriction.Expiry_Date >= CURRENT_DATE)
                EXCEPT ALL
                SELECT Foreigner_ID, Restriction_Decision_No
                FROM API_INTERNAL.Active_Restrictions)
           ) AS ADifference)
    UNION ALL
    SELECT '07 Residency including people without residency',
           (SELECT COUNT(*) FROM (
               (SELECT Foreigner_ID, Valid_From, Is_Valid
                FROM API_INTERNAL.Residency_Status
                EXCEPT ALL
                SELECT AForeigner.Foreigner_ID, AResidency.Valid_From,
                       CASE WHEN AResidency.Valid_From <= CURRENT_DATE
                                 AND AResidency.Residency_Valid_Until >= CURRENT_DATE
                            THEN 1 ELSE 0 END
                FROM ENTITY.Foreigners AS AForeigner
                LEFT JOIN ENTITY.Residencies AS AResidency
                    ON AResidency.Foreigner_ID = AForeigner.Foreigner_ID)
               UNION ALL
               (SELECT AForeigner.Foreigner_ID, AResidency.Valid_From,
                       CASE WHEN AResidency.Valid_From <= CURRENT_DATE
                                 AND AResidency.Residency_Valid_Until >= CURRENT_DATE
                            THEN 1 ELSE 0 END
                FROM ENTITY.Foreigners AS AForeigner
                LEFT JOIN ENTITY.Residencies AS AResidency
                    ON AResidency.Foreigner_ID = AForeigner.Foreigner_ID
                EXCEPT ALL
                SELECT Foreigner_ID, Valid_From, Is_Valid
                FROM API_INTERNAL.Residency_Status)
           ) AS ADifference)
    UNION ALL
    SELECT '08 Appointments preserve unassigned staff',
           (SELECT COUNT(*) FROM (
               (SELECT Appointment_ID, Foreigner_ID, Office_ID, Staff_ID
                FROM API_INTERNAL.Appointment_Overview
                EXCEPT ALL
                SELECT Appointment_ID, Foreigner_ID, Office_ID, Staff_ID
                FROM ENTITY.Appointments)
               UNION ALL
               (SELECT Appointment_ID, Foreigner_ID, Office_ID, Staff_ID
                FROM ENTITY.Appointments
                EXCEPT ALL
                SELECT Appointment_ID, Foreigner_ID, Office_ID, Staff_ID
                FROM API_INTERNAL.Appointment_Overview)
           ) AS ADifference)
    UNION ALL
    -- Recompute each dashboard flag independently from its dependent view.
    SELECT '09 Checkpoint overview flags',
           (SELECT COUNT(*)
            FROM API_INTERNAL.Border_Checkpoint_Overview AS ACheck
            WHERE ACheck.Has_Valid_Document IS DISTINCT FROM
                    CASE WHEN EXISTS (
                        SELECT 1 FROM API_INTERNAL.Travel_Document_Status AS ADoc
                        WHERE ADoc.Foreigner_ID = ACheck.Foreigner_ID
                          AND ADoc.Is_Valid = 1
                    ) THEN 1 ELSE 0 END
               OR ACheck.Has_Valid_Permit IS DISTINCT FROM
                    CASE WHEN EXISTS (
                        SELECT 1 FROM API_INTERNAL.Visa_Permit_Status AS APermit
                        WHERE APermit.Foreigner_ID = ACheck.Foreigner_ID
                          AND APermit.Is_Valid = 1
                    ) THEN 1 ELSE 0 END
               OR ACheck.Has_Active_Restriction IS DISTINCT FROM
                    CASE WHEN EXISTS (
                        SELECT 1 FROM API_INTERNAL.Active_Restrictions AS ARestriction
                        WHERE ARestriction.Foreigner_ID = ACheck.Foreigner_ID
                    ) THEN 1 ELSE 0 END
               OR ACheck.Is_Currently_Present IS DISTINCT FROM
                    CASE WHEN EXISTS (
                        SELECT 1 FROM API_INTERNAL.Currently_Present_Foreigners AS APresent
                        WHERE APresent.Foreigner_ID = ACheck.Foreigner_ID
                    ) THEN 1 ELSE 0 END)
    UNION ALL
    -- Operational Statistics must report correct dashboard aggregates.
    SELECT '10 Operational statistics aggregates',
           (SELECT COUNT(*)
            FROM API_INTERNAL.Operational_Statistics AS AStats
            WHERE AStats.Total_Foreigners IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Foreigners)
               OR AStats.Currently_Present_Foreigners IS DISTINCT FROM
                    (SELECT COUNT(DISTINCT Foreigner_ID)
                     FROM API_INTERNAL.Currently_Present_Foreigners)
               OR AStats.Total_Travel_Records IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Travel_Records)
               OR AStats.Total_Travel_Documents IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Travel_Documents)
               OR AStats.Valid_Travel_Documents IS DISTINCT FROM
                    (SELECT COUNT(DISTINCT Document_ID)
                     FROM API_INTERNAL.Travel_Document_Status WHERE Is_Valid = 1)
               OR AStats.Total_Visas_And_Permits IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Visas_And_Permits)
               OR AStats.Valid_Visas_And_Permits IS DISTINCT FROM
                    (SELECT COUNT(DISTINCT Visa_Permit_ID)
                     FROM API_INTERNAL.Visa_Permit_Status WHERE Is_Valid = 1)
               OR AStats.Foreigners_With_Active_Restrictions IS DISTINCT FROM
                    (SELECT COUNT(DISTINCT Foreigner_ID)
                     FROM API_INTERNAL.Active_Restrictions)
               OR AStats.Foreigners_With_Valid_Residency IS DISTINCT FROM
                    (SELECT COUNT(DISTINCT Foreigner_ID)
                     FROM API_INTERNAL.Residency_Status WHERE Is_Valid = 1)
               OR AStats.Total_Appointments IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Appointments)
               OR AStats.Unassigned_Appointments IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Appointments WHERE Staff_ID IS NULL)
               OR AStats.Total_Offices IS DISTINCT FROM
                    (SELECT COUNT(*) FROM ENTITY.Offices))
)
SELECT Test_Name, Mismatches,
       CASE WHEN Mismatches = 0 THEN 'PASS' ELSE 'FAIL' END AS Result
FROM AChecks
ORDER BY Test_Name;

-- D. KNOWN FIXTURE SANITY CHECK (the 5,000-person seed only):
-- A different dataset size is a test failure, not an SQL syntax issue.
SELECT '11 Seed contains 5000 foreigners' AS Test_Name,
       COUNT(*) AS Actual,
       5000::BIGINT AS Expected,
       CASE WHEN COUNT(*) = 5000 THEN 'PASS' ELSE 'FAIL' END AS Result
FROM ENTITY.Foreigners;

-- END | No INSERT / UPDATE / DELETE / TRUNCATE / DDL in this file.
