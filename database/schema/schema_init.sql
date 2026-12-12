-- ============================================
-- PART 1: TABLES
-- ============================================

-- 1. FOREIGNERS
CREATE TABLE Foreigners (
    Foreigner_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreign_National_ID VARCHAR(20) NOT NULL UNIQUE,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Date_of_Birth DATE,
    Nationality VARCHAR(100),
    Gender VARCHAR(30),
    Marital_Status VARCHAR(30),
    is_present BOOLEAN NOT NULL DEFAULT FALSE,

    CONSTRAINT chk_gender
        CHECK (Gender IN ('Male', 'Female', 'Other'))
);


-- 2. PERMIT TYPES
CREATE TABLE Permit_Types (
    Type_Name VARCHAR(100) PRIMARY KEY,
    Category VARCHAR(100) NOT NULL,
    Max_Allowed_Days INTEGER,

    CONSTRAINT chk_max_allowed_days
        CHECK (Max_Allowed_Days > 0)
);


-- 3. SYSTEM USERS
CREATE TABLE System_Users (
    Staff_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Department VARCHAR(100),
    Role VARCHAR(50) NOT NULL,
    Password_Hash TEXT NOT NULL,

    CONSTRAINT chk_user_role
        CHECK (Role IN ('Border Police', 'Migration Officer', 'Official', 'Admin'))
);


-- 4. TRAVEL DOCUMENTS
CREATE TABLE Travel_Documents (
    Document_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Serial_Number VARCHAR(50) NOT NULL,
    Document_Type VARCHAR(50) NOT NULL,
    Issued_Date DATE,
    Expiration_Date DATE,
    Issued_Country VARCHAR(100),
    Document_Status VARCHAR(30),

    CONSTRAINT fk_documents_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT chk_document_dates
        CHECK (Expiration_Date >= Issued_Date),

    CONSTRAINT chk_document_status
        CHECK (Document_Status IN ('Valid', 'Expired', 'Revoked', 'Lost'))
);


-- 5. TRAVEL RECORDS
CREATE TABLE Travel_Records (
    Travel_Record_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Used_Document_ID BIGINT,
    Entry_Date_Time TIMESTAMPTZ NOT NULL,
    Entered_Border_Line VARCHAR(100) NOT NULL,
    Exit_Date_Time TIMESTAMPTZ,
    Exit_Border_Line VARCHAR(100),

    CONSTRAINT fk_records_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT fk_records_document
        FOREIGN KEY (Used_Document_ID)
        REFERENCES Travel_Documents(Document_ID)
        ON DELETE SET NULL ON UPDATE CASCADE,

    CONSTRAINT chk_travel_dates
        CHECK (
            Exit_Date_Time IS NULL
            OR Exit_Date_Time >= Entry_Date_Time
        )
);


-- 6. VISAS AND PERMITS
CREATE TABLE Visas_And_Permits (
    Visa_Permit_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Permit_Type VARCHAR(100),
    Valid_From DATE NOT NULL,
    Valid_Until DATE,
    Permit_Status VARCHAR(30),

    CONSTRAINT fk_permits_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT fk_permits_type
        FOREIGN KEY (Permit_Type)
        REFERENCES Permit_Types(Type_Name)
        ON UPDATE CASCADE,

    CONSTRAINT chk_permit_dates
        CHECK (Valid_Until >= Valid_From),

    CONSTRAINT chk_permit_status
        CHECK (Permit_Status IN ('Active', 'Expired', 'Cancelled', 'Pending'))
);


-- 7. RESTRICTIONS
CREATE TABLE Restrictions (
    Restriction_Decision_No BIGINT PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Restriction_Code VARCHAR(50) NOT NULL,
    Reason TEXT,
    Imposed_Date DATE NOT NULL,
    Expiry_Date DATE,

    CONSTRAINT fk_restrictions_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT chk_restriction_dates
        CHECK (Expiry_Date >= Imposed_Date)
);


-- 8. RESIDENCIES (WEAK ENTITY)
CREATE TABLE Residencies (
    Foreigner_ID BIGINT NOT NULL,
    Valid_From DATE NOT NULL,
    Address TEXT NOT NULL,
    District VARCHAR(100),
    Province VARCHAR(100),
    Postal_Code VARCHAR(20),
    Residency_Valid_Until DATE,

    CONSTRAINT pk_residencies
        PRIMARY KEY (Foreigner_ID, Valid_From),

    CONSTRAINT fk_residencies_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT chk_residency_dates
        CHECK (Residency_Valid_Until >= Valid_From)
);


-- 9. APPOINTMENTS
CREATE TABLE Appointments (
    Appointment_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Appointment_Date TIMESTAMPTZ NOT NULL,
    Office_Location VARCHAR(100),
    Purpose_of_Visit VARCHAR(200),
    Appointment_Status VARCHAR(30),

    CONSTRAINT fk_appointments_foreigner
        FOREIGN KEY (Foreigner_ID)
        REFERENCES Foreigners(Foreigner_ID)
        ON DELETE CASCADE ON UPDATE CASCADE,

    CONSTRAINT chk_appointment_status
        CHECK (Appointment_Status IN ('Scheduled', 'Completed', 'Cancelled'))
);


-- 10. SYSTEM QUERY LOGS (WEAK ENTITY)
CREATE TABLE System_Query_Logs (
    Staff_ID BIGINT NOT NULL,
    Query_Sequence_No INTEGER NOT NULL,
    Executed_SQL_Query TEXT NOT NULL,
    Execution_Timestamp TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_system_query_logs
        PRIMARY KEY (Staff_ID, Query_Sequence_No),

    CONSTRAINT fk_query_logs_staff
        FOREIGN KEY (Staff_ID)
        REFERENCES System_Users(Staff_ID)
        ON UPDATE CASCADE,

    CONSTRAINT chk_query_sequence
        CHECK (Query_Sequence_No > 0)
);