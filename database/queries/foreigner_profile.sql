-- ============================================
-- Q.6 - FOREIGNER PROFILE
-- ============================================
-- Everything about one foreigner, read from the API_INTERNAL views.
--   psql -d fnms -v foreigner_id=1 -f database/queries/foreigner_profile.sql

\set ON_ERROR_STOP on

\if :{?foreigner_id}
\else
    \echo 'Usage: psql -d fnms -v foreigner_id=<id> -f foreigner_profile.sql'
    \quit
\endif

\echo '== Person'
SELECT
    AForeigner.Foreigner_ID,
    AForeigner.First_Name,
    AForeigner.Last_Name,
    AForeigner.Date_Of_Birth,
    API_INTERNAL.Calculate_Age(AForeigner.Date_Of_Birth) AS Age,
    AForeigner.Nationality,
    AForeigner.Gender,
    AExtra.Foreign_National_ID,
    AExtra.Marital_Status
FROM ENTITY.Foreigners AS AForeigner
LEFT JOIN ENTITY.Foreigner_Extra_Information AS AExtra
    ON AExtra.Foreigner_ID = AForeigner.Foreigner_ID
WHERE AForeigner.Foreigner_ID = :'foreigner_id'::BIGINT;

\echo '== Checkpoint (C.8)'
SELECT ACheck.Has_Valid_Document, ACheck.Has_Valid_Permit, ACheck.Has_Active_Restriction, ACheck.Is_Currently_Present
FROM API_INTERNAL.Border_Checkpoint_Overview AS ACheck
WHERE ACheck.Foreigner_ID = :'foreigner_id'::BIGINT;

\echo '== Travel documents (C.3)'
SELECT ADocument.Document_ID, ADocument.Serial_Number, ADocument.Document_Type, ADocument.Issued_Country,
       ADocument.Expiration_Date, ADocument.Document_Status, ADocument.Is_Valid
FROM API_INTERNAL.Travel_Document_Status AS ADocument
WHERE ADocument.Foreigner_ID = :'foreigner_id'::BIGINT
ORDER BY ADocument.Expiration_Date DESC;

\echo '== Visas and permits (C.4)'
SELECT APermit.Visa_Permit_ID, APermit.Type_Name, APermit.Valid_From, APermit.Valid_Until,
       APermit.Permit_Status, APermit.Is_Valid
FROM API_INTERNAL.Visa_Permit_Status AS APermit
WHERE APermit.Foreigner_ID = :'foreigner_id'::BIGINT
ORDER BY APermit.Valid_Until DESC;

\echo '== Restrictions'
SELECT ARestriction.Restriction_Decision_No, ARestriction.Restriction_Code, ARestriction.Reason,
       ARestriction.Imposed_Date, ARestriction.Expiry_Date,
       ARestriction.Imposed_Date <= CURRENT_DATE
           AND (ARestriction.Expiry_Date IS NULL OR ARestriction.Expiry_Date >= CURRENT_DATE) AS Is_Active
FROM RELATION.Subjected_To AS ASubject
INNER JOIN ENTITY.Restrictions AS ARestriction
    ON ARestriction.Restriction_Decision_No = ASubject.Restriction_Decision_No
WHERE ASubject.Foreigner_ID = :'foreigner_id'::BIGINT
ORDER BY ARestriction.Imposed_Date DESC;

\echo '== Residency (C.6)'
SELECT AResidency.Valid_From, AResidency.Residency_Valid_Until, AResidency.Address,
       AResidency.District, AResidency.Province, AResidency.Is_Valid
FROM API_INTERNAL.Residency_Status AS AResidency
WHERE AResidency.Foreigner_ID = :'foreigner_id'::BIGINT
  AND AResidency.Valid_From IS NOT NULL
ORDER BY AResidency.Valid_From DESC;

\echo '== Travel history (C.2)'
SELECT AHistory.Travel_Record_ID, AHistory.Entry_Date_Time, AHistory.Entered_Border_Line,
       AHistory.Exit_Date_Time, AHistory.Exit_Border_Line, AHistory.Serial_Number,
       AHistory.Entry_Staff_ID, AHistory.Exit_Staff_ID
FROM API_INTERNAL.Foreigner_Travel_History AS AHistory
WHERE AHistory.Foreigner_ID = :'foreigner_id'::BIGINT
ORDER BY AHistory.Entry_Date_Time DESC;
