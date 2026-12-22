WITH AChecks(check_name, violation_count) AS (
    SELECT 'Travel: entry/exit chronology', COUNT(*)::BIGINT
    FROM ENTITY.Travel_Records AS ATR
    WHERE ATR.Exit_Date_Time IS NOT NULL
      AND ATR.Exit_Date_Time < ATR.Entry_Date_Time
    UNION ALL
    SELECT 'Travel: incomplete exit pair', COUNT(*)::BIGINT
    FROM ENTITY.Travel_Records AS ATR
    WHERE (ATR.Exit_Date_Time IS NULL) <> (ATR.Exit_Border_Line IS NULL)
    UNION ALL
    SELECT 'Official exit without official entry', COUNT(*)::BIGINT
    FROM RELATION.Records_Exit AS ARX
    LEFT JOIN RELATION.Records_Entry AS ARE
        ON ARE.Travel_Record_ID = ARX.Travel_Record_ID
    WHERE ARE.Travel_Record_ID IS NULL
    UNION ALL
    SELECT 'Official exit without completed travel exit', COUNT(*)::BIGINT
    FROM RELATION.Records_Exit AS ARX
    JOIN ENTITY.Travel_Records AS ATR
        ON ATR.Travel_Record_ID = ARX.Travel_Record_ID
    WHERE ATR.Exit_Date_Time IS NULL OR ATR.Exit_Border_Line IS NULL
    UNION ALL
    SELECT 'Official entry without owner or document', COUNT(*)::BIGINT
    FROM RELATION.Records_Entry AS ARE
    LEFT JOIN RELATION.Has_Travel_Record AS AHTR
        ON AHTR.Travel_Record_ID = ARE.Travel_Record_ID
    LEFT JOIN RELATION.Used_In_Travel AS AUT
        ON AUT.Travel_Record_ID = ARE.Travel_Record_ID
    WHERE AHTR.Travel_Record_ID IS NULL OR AUT.Travel_Record_ID IS NULL
    UNION ALL
    SELECT 'Travel document owner mismatch', COUNT(*)::BIGINT
    FROM RELATION.Used_In_Travel AS AUT
    JOIN RELATION.Has_Travel_Record AS AHTR
        ON AHTR.Travel_Record_ID = AUT.Travel_Record_ID
    LEFT JOIN RELATION.Has_Travel_Document AS AHTD
        ON AHTD.Document_ID = AUT.Document_ID
    WHERE AHTD.Foreigner_ID IS DISTINCT FROM AHTR.Foreigner_ID
    UNION ALL
    SELECT 'Permit duration exceeds category limit', COUNT(*)::BIGINT
    FROM RELATION.Categorized AS AC
    JOIN ENTITY.Visas_And_Permits AS AVP
        ON AVP.Visa_Permit_ID = AC.Visa_Permit_ID
    JOIN ENTITY.Permit_Types AS APT
        ON APT.Type_Name = AC.Type_Name
    WHERE AVP.Valid_From IS NULL OR AVP.Valid_Until IS NULL
       OR APT.Max_Allowed_Days IS NULL
       OR AVP.Valid_Until < AVP.Valid_From
       OR (AVP.Valid_Until - AVP.Valid_From + 1) > APT.Max_Allowed_Days
    UNION ALL
    SELECT 'Foreigners with multiple open official travel cycles', COUNT(*)::BIGINT
    FROM (
        SELECT AHTR.Foreigner_ID
        FROM RELATION.Has_Travel_Record AS AHTR
        JOIN RELATION.Records_Entry AS ARE
            ON ARE.Travel_Record_ID = AHTR.Travel_Record_ID
        LEFT JOIN RELATION.Records_Exit AS ARX
            ON ARX.Travel_Record_ID = AHTR.Travel_Record_ID
        WHERE ARX.Travel_Record_ID IS NULL
        GROUP BY AHTR.Foreigner_ID
        HAVING COUNT(*) > 1
    ) AS ADuplicates
)
SELECT check_name, violation_count,
       CASE WHEN violation_count = 0 THEN 'PASS' ELSE 'FAIL / INVESTIGATE' END AS status
FROM AChecks
ORDER BY check_name;

SELECT 'Foreigners' AS table_name, COUNT(*) AS row_count FROM ENTITY.Foreigners
UNION ALL SELECT 'Travel_Records', COUNT(*) FROM ENTITY.Travel_Records
UNION ALL SELECT 'Travel_Documents', COUNT(*) FROM ENTITY.Travel_Documents
UNION ALL SELECT 'Visas_And_Permits', COUNT(*) FROM ENTITY.Visas_And_Permits
UNION ALL SELECT 'Records_Entry', COUNT(*) FROM RELATION.Records_Entry
UNION ALL SELECT 'Records_Exit', COUNT(*) FROM RELATION.Records_Exit
ORDER BY table_name;
