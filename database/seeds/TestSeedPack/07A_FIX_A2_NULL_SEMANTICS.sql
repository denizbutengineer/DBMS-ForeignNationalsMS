-- FNMS | A.2 OPTIONAL FIX (not read-only; replaces a FUNCTION definition)
-- PostgreSQL GREATEST(NULL,0) returns 0, not NULL.
-- STRICT makes Calculate_Days_Remaining(NULL) return NULL without evaluating body.
-- Run once ONLY IF 07_FUNCTION_TESTS_READ_ONLY.sql reports A2.04 FAIL.
CREATE OR REPLACE FUNCTION API_INTERNAL.Calculate_Days_Remaining(
    p_Expiration_Date DATE
)
RETURNS INTEGER
LANGUAGE SQL
STABLE
STRICT
AS $$
    SELECT GREATEST(p_Expiration_Date - CURRENT_DATE, 0);
$$;
