-- ============================================
-- K. Schematic Constraints
-- ============================================

BEGIN;



-- ============================================
-- K.0 FOREIGNER CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Foreigners
DROP CONSTRAINT IF EXISTS chk_foreigner_names_not_blank;

ALTER TABLE ENTITY.Foreigners
ADD CONSTRAINT chk_foreigner_names_not_blank
CHECK (
    BTRIM(First_Name) <> ''
    AND
    BTRIM(Last_Name) <> ''
);

ALTER TABLE ENTITY.Foreigners
DROP CONSTRAINT IF EXISTS chk_foreigner_gender;

ALTER TABLE ENTITY.Foreigners
ADD CONSTRAINT chk_foreigner_gender
CHECK (
    Gender IN (
        'Male',
        'Female',
        'Other'
    )
);



-- ============================================
-- K.1 FOREIGNER EXTRA INFORMATION CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Foreigner_Extra_Information
DROP CONSTRAINT IF EXISTS fk_extra_information_foreigner;

ALTER TABLE ENTITY.Foreigner_Extra_Information
ADD CONSTRAINT fk_extra_information_foreigner
FOREIGN KEY (Foreigner_ID)
REFERENCES ENTITY.Foreigners(Foreigner_ID)
ON DELETE CASCADE;


ALTER TABLE ENTITY.Foreigner_Extra_Information
DROP CONSTRAINT IF EXISTS uq_foreign_national_id;

ALTER TABLE ENTITY.Foreigner_Extra_Information
ADD CONSTRAINT uq_foreign_national_id
UNIQUE (Foreign_National_ID);


ALTER TABLE ENTITY.Foreigner_Extra_Information
DROP CONSTRAINT IF EXISTS chk_foreign_national_id_not_blank;

ALTER TABLE ENTITY.Foreigner_Extra_Information
ADD CONSTRAINT chk_foreign_national_id_not_blank
CHECK (
    Foreign_National_ID IS NULL
    OR BTRIM(Foreign_National_ID) <> ''
);


ALTER TABLE ENTITY.Foreigner_Extra_Information
DROP CONSTRAINT IF EXISTS chk_marital_status;

ALTER TABLE ENTITY.Foreigner_Extra_Information
ADD CONSTRAINT chk_marital_status
CHECK (
    Marital_Status IN (
        'Single',
        'Married',
        'Divorced',
        'Widowed',
        'Other'
    )
);



-- ============================================
-- K.2 TRAVEL DOCUMENTS CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Travel_Documents
ALTER COLUMN Issued_Country
SET NOT NULL;


ALTER TABLE ENTITY.Travel_Documents
ALTER COLUMN Document_Status
SET DEFAULT 'Valid';

ALTER TABLE ENTITY.Travel_Documents
ALTER COLUMN Document_Status
SET NOT NULL;


ALTER TABLE ENTITY.Travel_Documents
DROP CONSTRAINT IF EXISTS uq_travel_document_serial;

ALTER TABLE ENTITY.Travel_Documents
ADD CONSTRAINT uq_travel_document_serial
UNIQUE (Issued_Country, Serial_Number);

-- Case-insensitive duplicate guard: 'ab1' / 'AB1'
CREATE UNIQUE INDEX IF NOT EXISTS uq_travel_document_serial_ci
ON ENTITY.Travel_Documents (
    UPPER(Issued_Country),
    UPPER(Serial_Number)
);


ALTER TABLE ENTITY.Travel_Documents
DROP CONSTRAINT IF EXISTS chk_document_status;

ALTER TABLE ENTITY.Travel_Documents
ADD CONSTRAINT chk_document_status
CHECK (
    Document_Status IN (
        'Valid',
        'Expired',
        'Cancelled',
        'Lost'
    )
);


ALTER TABLE ENTITY.Travel_Documents
DROP CONSTRAINT IF EXISTS chk_document_text_not_blank;

ALTER TABLE ENTITY.Travel_Documents
ADD CONSTRAINT chk_document_text_not_blank
CHECK (
    BTRIM(Serial_Number) <> ''
    AND
    BTRIM(Document_Type) <> ''
    AND
    BTRIM(Issued_Country) <> ''
);



-- ============================================
-- K.3 TRAVEL RECORD CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Travel_Records
ALTER COLUMN Entered_Border_Line
SET NOT NULL;


ALTER TABLE ENTITY.Travel_Records
DROP CONSTRAINT IF EXISTS chk_exit_information;

ALTER TABLE ENTITY.Travel_Records
ADD CONSTRAINT chk_exit_information
CHECK (
    (
        Exit_Date_Time IS NULL
        AND Exit_Border_Line IS NULL
    )
    OR
    (
        Exit_Date_Time IS NOT NULL
        AND Exit_Border_Line IS NOT NULL
    )
);


ALTER TABLE ENTITY.Travel_Records
DROP CONSTRAINT IF EXISTS chk_entry_border_not_empty;

ALTER TABLE ENTITY.Travel_Records
ADD CONSTRAINT chk_entry_border_not_empty
CHECK (
    BTRIM(Entered_Border_Line) <> ''
);


ALTER TABLE ENTITY.Travel_Records
DROP CONSTRAINT IF EXISTS chk_exit_border_not_empty;

ALTER TABLE ENTITY.Travel_Records
ADD CONSTRAINT chk_exit_border_not_empty
CHECK (
    Exit_Border_Line IS NULL
    OR BTRIM(Exit_Border_Line) <> ''
);



-- ============================================
-- K.4 VISA AND PERMIT CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Visas_And_Permits
ALTER COLUMN Valid_Until
SET NOT NULL;

ALTER TABLE ENTITY.Visas_And_Permits
ALTER COLUMN Permit_Status
SET NOT NULL;


ALTER TABLE ENTITY.Visas_And_Permits
DROP CONSTRAINT IF EXISTS chk_permit_status;

ALTER TABLE ENTITY.Visas_And_Permits
ADD CONSTRAINT chk_permit_status
CHECK (
    Permit_Status IN (
        'Valid',
        'Expired',
        'Revoked',
        'Suspended',
        'Pending',
        'Cancelled'
    )
);


ALTER TABLE ENTITY.Permit_Types
ALTER COLUMN Max_Allowed_Days
SET NOT NULL;


ALTER TABLE ENTITY.Permit_Types
DROP CONSTRAINT IF EXISTS chk_permit_type_text_not_blank;

ALTER TABLE ENTITY.Permit_Types
ADD CONSTRAINT chk_permit_type_text_not_blank
CHECK (
    BTRIM(Type_Name) <> ''
    AND
    BTRIM(Category) <> ''
);



-- ============================================
-- K.5 OTHER ENTITY CONSTRAINTS
-- ============================================

ALTER TABLE ENTITY.Restrictions
DROP CONSTRAINT IF EXISTS chk_restriction_code_not_blank;

ALTER TABLE ENTITY.Restrictions
ADD CONSTRAINT chk_restriction_code_not_blank
CHECK (
    BTRIM(Restriction_Code) <> ''
);


ALTER TABLE ENTITY.Restrictions
DROP CONSTRAINT IF EXISTS chk_restriction_reason_not_blank;

ALTER TABLE ENTITY.Restrictions
ADD CONSTRAINT chk_restriction_reason_not_blank
CHECK (
    Reason IS NULL
    OR BTRIM(Reason) <> ''
);


ALTER TABLE ENTITY.Residencies
DROP CONSTRAINT IF EXISTS chk_residency_address_not_blank;

ALTER TABLE ENTITY.Residencies
ADD CONSTRAINT chk_residency_address_not_blank
CHECK (
    BTRIM(Address) <> ''
);


ALTER TABLE ENTITY.Residencies
DROP CONSTRAINT IF EXISTS chk_residency_location_not_blank;

ALTER TABLE ENTITY.Residencies
ADD CONSTRAINT chk_residency_location_not_blank
CHECK (
    (District IS NULL OR BTRIM(District) <> '')
    AND
    (Province IS NULL OR BTRIM(Province) <> '')
    AND
    (Postal_Code IS NULL OR BTRIM(Postal_Code) <> '')
);


-- ============================================
-- K.6 SYSTEM USER CONSTRAINTS
-- ============================================

ALTER TABLE APP_INTERNAL.System_Users
DROP CONSTRAINT IF EXISTS chk_system_user_text_not_blank;

ALTER TABLE APP_INTERNAL.System_Users
ADD CONSTRAINT chk_system_user_text_not_blank
CHECK (
    BTRIM(First_Name) <> ''
    AND
    BTRIM(Last_Name) <> ''
    AND
    BTRIM(Role) <> ''
    AND
    BTRIM(Password_Hash) <> ''
);


ALTER TABLE APP_INTERNAL.System_Users
DROP CONSTRAINT IF EXISTS chk_system_user_role;

ALTER TABLE APP_INTERNAL.System_Users
ADD CONSTRAINT chk_system_user_role
CHECK (
    Role IN (
        'Admin',
        'Border Police',
        'Migration Officer',
        'Official'
    )
);


COMMIT;
