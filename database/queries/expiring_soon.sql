-- ============================================
-- Q.7 - DOCUMENTS AND PERMITS EXPIRING SOON
-- ============================================
--   psql -d fnms -f database/queries/expiring_soon.sql
--   psql -d fnms -v days=7 -f database/queries/expiring_soon.sql

\set ON_ERROR_STOP on

\if :{?days}
\else
    \set days 30
\endif

\echo '== Valid travel documents expiring within' :days 'days'
SELECT
    ADocument.Foreigner_ID, ADocument.First_Name, ADocument.Last_Name,
    ADocument.Document_ID, ADocument.Serial_Number, ADocument.Document_Type,
    ADocument.Expiration_Date,
    API_INTERNAL.Calculate_Days_Remaining(ADocument.Expiration_Date) AS Days_Remaining
FROM API_INTERNAL.Travel_Document_Status AS ADocument
WHERE ADocument.Is_Valid = 1
  AND ADocument.Expiration_Date <= CURRENT_DATE + :'days'::INTEGER
ORDER BY ADocument.Expiration_Date, ADocument.Foreigner_ID;

\echo '== Valid visas and permits expiring within' :days 'days'
SELECT
    APermit.Foreigner_ID, APermit.First_Name, APermit.Last_Name,
    APermit.Visa_Permit_ID, APermit.Type_Name, APermit.Valid_Until,
    API_INTERNAL.Calculate_Days_Remaining(APermit.Valid_Until) AS Days_Remaining
FROM API_INTERNAL.Visa_Permit_Status AS APermit
WHERE APermit.Is_Valid = 1
  AND APermit.Valid_Until <= CURRENT_DATE + :'days'::INTEGER
ORDER BY APermit.Valid_Until, APermit.Foreigner_ID;
