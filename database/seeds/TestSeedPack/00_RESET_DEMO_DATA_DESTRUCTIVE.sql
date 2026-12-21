-- FNMS 5000 DATASET | EXPLICIT DESTRUCTIVE RESET
-- WARNING: DELETE ALL CURRENT DATA IN ALL 20 FNMS TABLES, INCLUDING AUDIT LOGS.
-- BACK UP THE DATABASE BEFORE RUNNING THIS FILE.
-- Run once on a dedicated demonstration database, then execute parts 01..04.
--
-- Compatibility: older project schema may lack Offices/Appointment.Office_ID.
BEGIN;

CREATE TABLE IF NOT EXISTS ENTITY.Offices (
    Office_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Office_Name VARCHAR(100) NOT NULL,
    Province VARCHAR(100) NOT NULL,
    Address VARCHAR(100) NOT NULL
);

ALTER TABLE ENTITY.Appointments
    ADD COLUMN IF NOT EXISTS Office_ID BIGINT;

DO $$
BEGIN
    IF NOT EXISTS (
       SELECT 1 FROM pg_constraint
       WHERE conrelid = 'entity.appointments'::regclass
         AND contype = 'f'
         AND confrelid = 'entity.offices'::regclass
    ) THEN
        ALTER TABLE ENTITY.Appointments
            ADD CONSTRAINT fk_appointments_office
            FOREIGN KEY (Office_ID) REFERENCES ENTITY.Offices(Office_ID);
    END IF;
END;
$$;

-- List both sides of every FK; no CASCADE outside declared FNMS tables.
TRUNCATE TABLE
    RELATION.Records_Exit,
    RELATION.Records_Entry,
    RELATION.Used_In_Travel,
    RELATION.Has_Travel_Record,
    RELATION.Has_Travel_Document,
    RELATION.Subjected_To,
    RELATION.Categorized,
    RELATION.Has_Visa_Or_Permit,
    RELATION.Updates,
    APP_INTERNAL.System_Query_Logs,
    ENTITY.Appointments,
    ENTITY.Residencies,
    ENTITY.Restrictions,
    ENTITY.Travel_Records,
    ENTITY.Travel_Documents,
    ENTITY.Visas_And_Permits,
    ENTITY.Permit_Types,
    ENTITY.Offices,
    ENTITY.Foreigners,
    APP_INTERNAL.System_Users
RESTART IDENTITY;

ALTER TABLE ENTITY.Appointments
    ALTER COLUMN Office_ID SET NOT NULL;

COMMIT;
