-- ============================================
-- C - API INTERNAL VIEWS
-- ============================================



-- ============================================
-- C.0 - FOREIGNER SUMMARY
-- ============================================
CREATE OR REPLACE VIEW API_INTERNAL.Foreigner_Summary AS
SELECT  
        F.Foreigner_ID,
        F.First_Name,
        F.Last_Name,
        F.Nationality

FROM    ENTITY.Foreigners AS F ;


-- ============================================
-- C.1 - CURRENTLY RESIDENT FOREIGNERS
-- ============================================
CREATE OR REPLACE VIEW API_INTERNAL.Currently_Present_Foreigners AS
SELECT
    F.Foreigner_ID,
    F.First_Name,
    F.Last_Name,
    F.Nationality,
    TR.Entry_Date_Time,
    TR.Entered_Border_Line

FROM ENTITY.Foreigners AS F

INNER JOIN RELATION.Has_Travel_Record AS HTR
    ON F.Foreigner_ID = HTR.Foreigner_ID

INNER JOIN RELATION.Records_Entry AS RE
    ON HTR.Travel_Record_ID = RE.Travel_Record_ID

INNER JOIN ENTITY.Travel_Records AS TR
    ON HTR.Travel_Record_ID = TR.Travel_Record_ID

LEFT JOIN RELATION.Records_Exit AS RX
    ON TR.Travel_Record_ID = RX.Travel_Record_ID

WHERE RX.Travel_Record_ID IS NULL;


-- ============================================
-- C.2 - FOREIGNER TRAVEL HISTORY SUMMARY
-- ============================================




CREATE OR REPLACE VIEW API_INTERNAL.Foreigner_Travel_History AS
SELECT
        AForeigner.Foreigner_ID,
        AForeigner.First_Name,
        AForeigner.Last_Name,
        AForeigner.Nationality,
        AResult.Travel_Record_ID,
        AResult.Entry_Date_Time,
        AResult.Exit_Date_Time,
        AResult.Entered_Border_Line,
        AResult.Exit_Border_Line
   
FROM ENTITY.Foreigners as AForeigner

INNER JOIN RELATION.Has_Travel_Record AS AFTR
    ON AForeigner.Foreigner_ID = AFTR.Foreigner_ID

INNER JOIN ENTITY.Travel_Records AS AResult
    ON AFTR.Travel_Record_ID = AResult.Travel_Record_ID;




-- ============================================
-- C.3 - TRAVEL DOCUMENT STATUS
-- ============================================


CREATE OR REPLACE VIEW API_INTERNAL.Travel_Document_Status AS
SELECT
    AF.Foreigner_ID,
    AF.First_Name,
    AF.Last_Name,

    ATD.Document_ID,
    ATD.Serial_Number,
    ATD.Document_Type,
    ATD.Issued_Country,
    ATD.Expiration_Date,
    ATD.Document_Status,

    CASE
        WHEN ATD.Expiration_Date >= CURRENT_DATE
             AND ATD.Document_Status = 'Valid'
        THEN 1
        ELSE 0
    END AS Is_Valid

FROM ENTITY.Foreigners AS AF

INNER JOIN RELATION.Has_Travel_Document AS AHTD
    ON AF.Foreigner_ID = AHTD.Foreigner_ID

INNER JOIN ENTITY.Travel_Documents AS ATD
    ON AHTD.Document_ID = ATD.Document_ID;





-- ============================================
-- C.4 - VISA PERMIT STATUS
-- ============================================
CREATE OR REPLACE VIEW API_INTERNAL.Visa_Permit_Status AS
SELECT
    AForeigner.Foreigner_ID,
    AForeigner.First_Name,
    AForeigner.Last_Name,

    AVisaPermit.Visa_Permit_ID,
    APermitType.Type_Name,
    APermitType.Category,
    APermitType.Max_Allowed_Days,

    AVisaPermit.Valid_From,
    AVisaPermit.Valid_Until,
    AVisaPermit.Permit_Status,

    CASE
        WHEN AVisaPermit.Valid_From <= CURRENT_DATE
         AND AVisaPermit.Valid_Until >= CURRENT_DATE
         AND AVisaPermit.Permit_Status = 'Valid'
        THEN 1
        ELSE 0
    END AS Is_Valid

FROM ENTITY.Foreigners AS AForeigner

INNER JOIN RELATION.Has_Visa_Or_Permit AS AHasVisaPermit
    ON AForeigner.Foreigner_ID = AHasVisaPermit.Foreigner_ID

INNER JOIN ENTITY.Visas_And_Permits AS AVisaPermit
    ON AHasVisaPermit.Visa_Permit_ID = AVisaPermit.Visa_Permit_ID

INNER JOIN RELATION.Categorized AS ACategorized
    ON AVisaPermit.Visa_Permit_ID = ACategorized.Visa_Permit_ID

INNER JOIN ENTITY.Permit_Types AS APermitType
    ON ACategorized.Type_Name = APermitType.Type_Name;



-- ============================================
-- C.5 - ACTIVE RESTRICTIONS
-- ============================================

CREATE OR REPLACE VIEW API_INTERNAL.Active_Restrictions AS
SELECT
    AForeigner.Foreigner_ID,
    AForeigner.First_Name,
    AForeigner.Last_Name,

    ARestriction.Restriction_Decision_No,
    ARestriction.Restriction_Code,
    ARestriction.Reason,
    ARestriction.Imposed_Date,
    ARestriction.Expiry_Date

FROM ENTITY.Foreigners AS AForeigner

INNER JOIN RELATION.Subjected_To AS ASubjectedTo
    ON AForeigner.Foreigner_ID = ASubjectedTo.Foreigner_ID

INNER JOIN ENTITY.Restrictions AS ARestriction
    ON ASubjectedTo.Restriction_Decision_No =
       ARestriction.Restriction_Decision_No

WHERE
    ARestriction.Imposed_Date <= CURRENT_DATE
    AND (
        ARestriction.Expiry_Date >= CURRENT_DATE
        OR ARestriction.Expiry_Date IS NULL
    );




-- ============================================
-- C.6 - RESIDENCY STATUS
-- ============================================
CREATE OR REPLACE VIEW API_INTERNAL.Residency_Status AS
SELECT
    AForeigner.Foreigner_ID,
    AForeigner.First_Name,
    AForeigner.Last_Name,

    AResidency.Address,
    AResidency.District,
    AResidency.Province,
    AResidency.Postal_Code,

    AResidency.Valid_From,
    AResidency.Residency_Valid_Until,

    CASE
        WHEN AResidency.Valid_From <= CURRENT_DATE
         AND AResidency.Residency_Valid_Until >= CURRENT_DATE
        THEN 1
        ELSE 0
    END AS Is_Valid

FROM ENTITY.Foreigners AS AForeigner

LEFT JOIN ENTITY.Residencies AS AResidency
    ON AForeigner.Foreigner_ID = AResidency.Foreigner_ID;

-- ============================================
-- C.7 - APPOINTMENT OVERVIEW
-- ============================================

CREATE OR REPLACE VIEW API_INTERNAL.Appointment_Overview AS
SELECT
    AAppointment.Appointment_ID,
    AAppointment.Appointment_Date_Time,
    AAppointment.Appointment_Type,
    AAppointment.Appointment_Status,

    AForeigner.Foreigner_ID,
    AForeigner.First_Name AS Foreigner_First_Name,
    AForeigner.Last_Name AS Foreigner_Last_Name,

    AOffice.Office_ID,
    AOffice.Office_Name,
    AOffice.Province,

    AStaff.Staff_ID,
    AStaff.First_Name AS Staff_First_Name,
    AStaff.Last_Name AS Staff_Last_Name

FROM ENTITY.Appointments AS AAppointment

INNER JOIN ENTITY.Foreigners AS AForeigner
    ON AAppointment.Foreigner_ID = AForeigner.Foreigner_ID

INNER JOIN ENTITY.Offices AS AOffice
    ON AAppointment.Office_ID = AOffice.Office_ID

LEFT JOIN APP_INTERNAL.System_Users AS AStaff
    ON AAppointment.Staff_ID = AStaff.Staff_ID;


-- ============================================
-- C.8 - BORDER CHECKPOINT OVERVIEW
-- ============================================

CREATE OR REPLACE VIEW API_INTERNAL.Border_Checkpoint_Overview AS
SELECT
    AForeigner.Foreigner_ID,
    AForeigner.First_Name,
    AForeigner.Last_Name,
    AForeigner.Nationality,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM API_INTERNAL.Travel_Document_Status AS ADocument
            WHERE ADocument.Foreigner_ID = AForeigner.Foreigner_ID
              AND ADocument.Is_Valid = 1
        )
        THEN 1 ELSE 0
    END AS Has_Valid_Document,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM API_INTERNAL.Visa_Permit_Status AS APermit
            WHERE APermit.Foreigner_ID = AForeigner.Foreigner_ID
              AND APermit.Is_Valid = 1
        )
        THEN 1 ELSE 0
    END AS Has_Valid_Permit,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM API_INTERNAL.Active_Restrictions AS ARestriction
            WHERE ARestriction.Foreigner_ID = AForeigner.Foreigner_ID
        )
        THEN 1 ELSE 0
    END AS Has_Active_Restriction,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM API_INTERNAL.Currently_Present_Foreigners AS APresent
            WHERE APresent.Foreigner_ID = AForeigner.Foreigner_ID
        )
        THEN 1 ELSE 0
    END AS Is_Currently_Present

FROM API_INTERNAL.Foreigner_Summary AS AForeigner;


-- ============================================
-- C.9 - OPERATIONAL STATISTICS
-- ============================================



CREATE OR REPLACE VIEW API_INTERNAL.Operational_Statistics AS
SELECT

    -- FOREIGNERS
    (
        SELECT COUNT(*)
        FROM ENTITY.Foreigners AS AForeigner
    ) AS Total_Foreigners,

    (
        SELECT COUNT(DISTINCT APresent.Foreigner_ID)
        FROM API_INTERNAL.Currently_Present_Foreigners AS APresent
    ) AS Currently_Present_Foreigners,

    -- TRAVEL RECORDS
    (
        SELECT COUNT(*)
        FROM ENTITY.Travel_Records AS ATravelRecord
    ) AS Total_Travel_Records,

    -- TRAVEL DOCUMENTS
    (
        SELECT COUNT(*)
        FROM ENTITY.Travel_Documents AS ADocument
    ) AS Total_Travel_Documents,

    (
        SELECT COUNT(DISTINCT ADocument.Document_ID)
        FROM API_INTERNAL.Travel_Document_Status AS ADocument
        WHERE ADocument.Is_Valid = 1
    ) AS Valid_Travel_Documents,

    -- VISAS AND PERMITS
    (
        SELECT COUNT(*)
        FROM ENTITY.Visas_And_Permits AS AVisaPermit
    ) AS Total_Visas_And_Permits,

    (
        SELECT COUNT(DISTINCT APermit.Visa_Permit_ID)
        FROM API_INTERNAL.Visa_Permit_Status AS APermit
        WHERE APermit.Is_Valid = 1
    ) AS Valid_Visas_And_Permits,

    -- RESTRICTIONS
    (
        SELECT COUNT(DISTINCT ARestriction.Foreigner_ID)
        FROM API_INTERNAL.Active_Restrictions AS ARestriction
    ) AS Foreigners_With_Active_Restrictions,

    -- RESIDENCIES
    (
        SELECT COUNT(DISTINCT AResidency.Foreigner_ID)
        FROM API_INTERNAL.Residency_Status AS AResidency
        WHERE AResidency.Is_Valid = 1
    ) AS Foreigners_With_Valid_Residency,

    -- APPOINTMENTS
    (
        SELECT COUNT(*)
        FROM ENTITY.Appointments AS AAppointment
    ) AS Total_Appointments,

    (
        SELECT COUNT(*)
        FROM ENTITY.Appointments AS AAppointment
        WHERE AAppointment.Staff_ID IS NULL
    ) AS Unassigned_Appointments,

    -- OFFICES
    (
        SELECT COUNT(*)
        FROM ENTITY.Offices AS AOffice
    ) AS Total_Offices;
