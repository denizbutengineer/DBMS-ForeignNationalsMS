-- ============================================
-- 0. APP_INTERNAL SCHEMA
-- ============================================
CREATE SCHEMA IF NOT EXISTS APP_INTERNAL;

-- ============================================
-- 1. SYSTEM USERS
-- ============================================

CREATE TABLE APP_INTERNAL.System_Users (
    Staff_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Department VARCHAR(100),
    Role VARCHAR(50) NOT NULL,
    Password_Hash TEXT NOT NULL
);


-- ============================================
-- 2. SYSTEM QUERY LOGS (WEAK ENTITY)
-- ============================================

CREATE TABLE APP_INTERNAL.System_Query_Logs (
    Staff_ID BIGINT NOT NULL,
    Query_Sequence_No INTEGER NOT NULL,
    Executed_SQL_Query TEXT NOT NULL,
    Execution_Timestamp TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_system_query_logs
        PRIMARY KEY (Staff_ID, Query_Sequence_No),

    CONSTRAINT fk_query_logs_staff
        FOREIGN KEY (Staff_ID)
        REFERENCES APP_INTERNAL.System_Users(Staff_ID),

    CONSTRAINT chk_query_sequence
        CHECK (Query_Sequence_No > 0)
);