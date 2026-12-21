-- FNMS 5000 DATASET | VERIFICATION (read-only)
SELECT 'foreigners' AS dataset, COUNT(*) AS records FROM ENTITY.Foreigners
UNION ALL SELECT 'staff', COUNT(*) FROM APP_INTERNAL.System_Users
UNION ALL SELECT 'offices', COUNT(*) FROM ENTITY.Offices
UNION ALL SELECT 'travel_documents', COUNT(*) FROM ENTITY.Travel_Documents
UNION ALL SELECT 'has_travel_document', COUNT(*) FROM RELATION.Has_Travel_Document
UNION ALL SELECT 'travel_records', COUNT(*) FROM ENTITY.Travel_Records
UNION ALL SELECT 'has_travel_record', COUNT(*) FROM RELATION.Has_Travel_Record
UNION ALL SELECT 'used_in_travel', COUNT(*) FROM RELATION.Used_In_Travel
UNION ALL SELECT 'records_entry', COUNT(*) FROM RELATION.Records_Entry
UNION ALL SELECT 'records_exit', COUNT(*) FROM RELATION.Records_Exit
UNION ALL SELECT 'visas_and_permits', COUNT(*) FROM ENTITY.Visas_And_Permits
UNION ALL SELECT 'categorized', COUNT(*) FROM RELATION.Categorized
UNION ALL SELECT 'has_visa_or_permit', COUNT(*) FROM RELATION.Has_Visa_Or_Permit
UNION ALL SELECT 'restrictions', COUNT(*) FROM ENTITY.Restrictions
UNION ALL SELECT 'subjected_to', COUNT(*) FROM RELATION.Subjected_To
UNION ALL SELECT 'residencies', COUNT(*) FROM ENTITY.Residencies
UNION ALL SELECT 'appointments', COUNT(*) FROM ENTITY.Appointments
UNION ALL SELECT 'updates', COUNT(*) FROM RELATION.Updates
UNION ALL SELECT 'query_logs', COUNT(*) FROM APP_INTERNAL.System_Query_Logs
ORDER BY dataset;

-- Officially present foreign nationals (entry with no exit)
SELECT COUNT(DISTINCT AHasTravel.Foreigner_ID) AS Currently_Present
FROM RELATION.Records_Entry AS AEntry
INNER JOIN RELATION.Has_Travel_Record AS AHasTravel
    ON AHasTravel.Travel_Record_ID = AEntry.Travel_Record_ID
LEFT JOIN RELATION.Records_Exit AS AExit
    ON AExit.Travel_Record_ID = AEntry.Travel_Record_ID
WHERE AExit.Travel_Record_ID IS NULL;

-- Document owner must match travel record owner: EXPECT 0.
SELECT COUNT(*) AS Ownership_Mismatches
FROM RELATION.Used_In_Travel AS AUsed
JOIN RELATION.Has_Travel_Record AS ATravelOwner
    ON ATravelOwner.Travel_Record_ID = AUsed.Travel_Record_ID
JOIN RELATION.Has_Travel_Document AS ADocumentOwner
    ON ADocumentOwner.Document_ID = AUsed.Document_ID
WHERE ATravelOwner.Foreigner_ID <> ADocumentOwner.Foreigner_ID;

-- A person should have at most one unfinished official journey: EXPECT 0.
SELECT COUNT(*) AS People_With_Multiple_Open_Entries
FROM (
  SELECT AHasTravel.Foreigner_ID
  FROM RELATION.Records_Entry AS AEntry
  INNER JOIN RELATION.Has_Travel_Record AS AHasTravel
      ON AEntry.Travel_Record_ID = AHasTravel.Travel_Record_ID
  LEFT JOIN RELATION.Records_Exit AS AExit
      ON AEntry.Travel_Record_ID = AExit.Travel_Record_ID
  WHERE AExit.Travel_Record_ID IS NULL
  GROUP BY AHasTravel.Foreigner_ID
  HAVING COUNT(*) > 1
) AS AInvalid;

-- Mismatch between exit relationship and stored exit timestamp: EXPECT 0.
SELECT COUNT(*) AS Exit_Record_Timestamp_Mismatches
FROM ENTITY.Travel_Records AS ATravel
LEFT JOIN RELATION.Records_Exit AS AExit
    ON ATravel.Travel_Record_ID = AExit.Travel_Record_ID
WHERE (ATravel.Exit_Date_Time IS NULL) <> (AExit.Travel_Record_ID IS NULL);

-- Permit duration must not exceed category's maximum: EXPECT 0.
SELECT COUNT(*) AS Invalid_Permit_Durations
FROM ENTITY.Visas_And_Permits AS APermit
JOIN RELATION.Categorized AS ACategorized
    ON APermit.Visa_Permit_ID = ACategorized.Visa_Permit_ID
JOIN ENTITY.Permit_Types AS AType
    ON ACategorized.Type_Name = AType.Type_Name
WHERE APermit.Valid_Until - APermit.Valid_From + 1 > AType.Max_Allowed_Days;

-- Illustrative status distributions.
SELECT Document_Status, COUNT(*) FROM ENTITY.Travel_Documents GROUP BY Document_Status ORDER BY 1;
SELECT Permit_Status, COUNT(*) FROM ENTITY.Visas_And_Permits GROUP BY Permit_Status ORDER BY 1;
SELECT Appointment_Status, COUNT(*) FROM ENTITY.Appointments GROUP BY Appointment_Status ORDER BY 1;

-- Fail loudly if the core fixture was imported incompletely.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM ENTITY.Foreigners) <> 5000 THEN
        RAISE EXCEPTION 'Expected exactly 5000 foreigners after import';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM RELATION.Records_Entry)
       OR NOT EXISTS (SELECT 1 FROM RELATION.Records_Exit) THEN
        RAISE EXCEPTION 'Entry/exit relation data is missing';
    END IF;
END;
$$;
