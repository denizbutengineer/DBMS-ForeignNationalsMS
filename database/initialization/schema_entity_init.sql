-- ============================================
-- 0. ENTITY SCHEMA
-- ============================================
CREATE SCHEMA IF NOT EXISTS ENTITY;



-- ============================================
-- 1. FOREIGNERS
-- ============================================

CREATE TABLE ENTITY.Foreigners (
    Foreigner_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Date_of_Birth DATE,
    Nationality VARCHAR(100),
    Gender VARCHAR(30)
);


-- ============================================
-- 2. TRAVEL DOCUMENTS
-- ============================================

CREATE TABLE ENTITY.Travel_Documents (
    Document_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Serial_Number VARCHAR(50) NOT NULL,
    Document_Type VARCHAR(50) NOT NULL,
    Issued_Date DATE,
    Expiration_Date DATE,
    Issued_Country VARCHAR(100),
    Document_Status VARCHAR(30),

    CONSTRAINT chk_document_dates
        CHECK (Expiration_Date >= Issued_Date)
);


-- ============================================
-- 3. TRAVEL RECORDS
-- ============================================

CREATE TABLE ENTITY.Travel_Records (
    Travel_Record_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Entry_Date_Time TIMESTAMPTZ NOT NULL,
    Entered_Border_Line VARCHAR(100) NOT NULL,
    Exit_Date_Time TIMESTAMPTZ,
    Exit_Border_Line VARCHAR(100),

    CONSTRAINT chk_travel_dates
        CHECK (
            Exit_Date_Time IS NULL
            OR Exit_Date_Time >= Entry_Date_Time
        )
);


-- ============================================
-- 4. RESTRICTIONS
-- ============================================

CREATE TABLE ENTITY.Restrictions (
    Restriction_Decision_No BIGINT PRIMARY KEY,
    Restriction_Code VARCHAR(50) NOT NULL,
    Reason TEXT,
    Imposed_Date DATE NOT NULL,
    Expiry_Date DATE,

    CONSTRAINT chk_restriction_dates
        CHECK (Expiry_Date >= Imposed_Date)
);


-- ============================================
-- 5. RESIDENCIES (WEAK ENTITY)
-- ============================================

CREATE TABLE ENTITY.Residencies (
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
        REFERENCES ENTITY.Foreigners(Foreigner_ID),

    CONSTRAINT chk_residency_dates
        CHECK (Residency_Valid_Until >= Valid_From)
);


-- ============================================
-- 6. VISAS AND PERMITS
-- ============================================

CREATE TABLE ENTITY.Visas_And_Permits (
    Visa_Permit_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Valid_From DATE NOT NULL,
    Valid_Until DATE,
    Permit_Status VARCHAR(30),

    CONSTRAINT chk_permit_dates
        CHECK (Valid_Until >= Valid_From)
);


-- ============================================
-- 7. PERMIT TYPES
-- ============================================

CREATE TABLE ENTITY.Permit_Types (
    Type_Name VARCHAR(100) PRIMARY KEY,
    Category VARCHAR(100) NOT NULL,
    Max_Allowed_Days INTEGER,

    CONSTRAINT chk_max_allowed_days
        CHECK (Max_Allowed_Days > 0)
);


-- ============================================
-- 8. OFFICES
-- ============================================
CREATE TABLE ENTITY.Offices (
    Office_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Office_Name VARCHAR(100)    NOT NULL,
    Province VARCHAR(100)       NOT NULL,
    Address VARCHAR(100)        NOT NULL
);

-- ============================================
-- 9. APPOINTMENTS
-- ============================================

CREATE TABLE ENTITY.Appointments (
    Appointment_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,
    Staff_ID BIGINT,
    Appointment_Date_Time TIMESTAMPTZ NOT NULL,
    Office_ID BIGINT NOT NULL,
    Appointment_Type VARCHAR(100) NOT NULL,
    Appointment_Status VARCHAR(30) NOT NULL,

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID),

    FOREIGN KEY (Staff_ID)
        REFERENCES APP_INTERNAL.System_Users(Staff_ID),

    FOREIGN KEY (Office_ID)
        REFERENCES ENTITY.Offices(Office_ID)
        ON UPDATE CASCADE
    
);


