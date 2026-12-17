
-- ============================================
-- 0. RELATION SCHEMA
-- ============================================

CREATE SCHEMA IF NOT EXISTS RELATION;


-- ============================================
-- 1. HAS TRAVEL DOCUMENT
-- ============================================

CREATE TABLE RELATION.Has_Travel_Document (
    Document_ID BIGINT PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,

    FOREIGN KEY (Document_ID)
        REFERENCES ENTITY.Travel_Documents(Document_ID),

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID)
);


-- ============================================
-- 2. HAS TRAVEL RECORD
-- ============================================

CREATE TABLE RELATION.Has_Travel_Record (
    Travel_Record_ID BIGINT PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,

    FOREIGN KEY (Travel_Record_ID)
        REFERENCES ENTITY.Travel_Records(Travel_Record_ID),

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID)
);


-- ============================================
-- 3. USED IN TRAVEL
-- ============================================

CREATE TABLE RELATION.Used_In_Travel (
    Travel_Record_ID BIGINT PRIMARY KEY,
    Document_ID BIGINT NOT NULL,

    FOREIGN KEY (Travel_Record_ID)
        REFERENCES ENTITY.Travel_Records(Travel_Record_ID),

    FOREIGN KEY (Document_ID)
        REFERENCES ENTITY.Travel_Documents(Document_ID)
);


-- ============================================
-- 4. SUBJECTED TO
-- ============================================

CREATE TABLE RELATION.Subjected_To (
    Restriction_Decision_No BIGINT PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,

    FOREIGN KEY (Restriction_Decision_No)
        REFERENCES ENTITY.Restrictions(Restriction_Decision_No),

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID)
);


-- ============================================
-- 5. HAS VISA OR PERMIT
-- ============================================

CREATE TABLE RELATION.Has_Visa_Or_Permit (
    Visa_Permit_ID BIGINT PRIMARY KEY,
    Foreigner_ID BIGINT NOT NULL,

    FOREIGN KEY (Visa_Permit_ID)
        REFERENCES ENTITY.Visas_And_Permits(Visa_Permit_ID),

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID)
);


-- ============================================
-- 6. CATEGORIZED
-- ============================================

CREATE TABLE RELATION.Categorized (
    Visa_Permit_ID BIGINT PRIMARY KEY,
    Type_Name VARCHAR(100) NOT NULL,

    FOREIGN KEY (Visa_Permit_ID)
        REFERENCES ENTITY.Visas_And_Permits(Visa_Permit_ID),

    FOREIGN KEY (Type_Name)
        REFERENCES ENTITY.Permit_Types(Type_Name)
);


-- ============================================
-- 7. UPDATES (M:N)
-- ============================================

CREATE TABLE RELATION.Updates (
    Staff_ID BIGINT NOT NULL,
    Foreigner_ID BIGINT NOT NULL,

    PRIMARY KEY (Staff_ID, Foreigner_ID),

    FOREIGN KEY (Staff_ID)
        REFERENCES APP_INTERNAL.System_Users(Staff_ID),

    FOREIGN KEY (Foreigner_ID)
        REFERENCES ENTITY.Foreigners(Foreigner_ID)
);


-- ============================================
-- 8. RECORDS ENTRY
-- ============================================

CREATE TABLE RELATION.Records_Entry (
    Travel_Record_ID BIGINT PRIMARY KEY,
    Staff_ID BIGINT NOT NULL,

    FOREIGN KEY (Travel_Record_ID)
        REFERENCES ENTITY.Travel_Records(Travel_Record_ID),

    FOREIGN KEY (Staff_ID)
        REFERENCES APP_INTERNAL.System_Users(Staff_ID)
);


-- ============================================
-- 9. RECORDS EXIT
-- ============================================

CREATE TABLE RELATION.Records_Exit (
    Travel_Record_ID BIGINT PRIMARY KEY,
    Staff_ID BIGINT NOT NULL,

    FOREIGN KEY (Travel_Record_ID)
        REFERENCES ENTITY.Travel_Records(Travel_Record_ID),

    FOREIGN KEY (Staff_ID)
        REFERENCES APP_INTERNAL.System_Users(Staff_ID)
);
