-- ==================================================================
-- OPTIONAL ROUTINE DEFINITIONS: FNMS API_INTERNAL A.1-A.6
-- Use only if functions are missing or you want the reviewed version.
-- Run AFTER all 10 Views (A.5 depends on Active_Restrictions).
-- These CREATE OR REPLACE routines do not change existing seed data.
-- A.2 uses STRICT to ensure a NULL input produces NULL.
-- ==================================================================

-- A.1 Calculate_Age
CREATE OR REPLACE FUNCTION API_INTERNAL.Calculate_Age(p_Date_of_Birth DATE)
RETURNS INTEGER LANGUAGE SQL STABLE AS $$
    SELECT EXTRACT(YEAR FROM AGE(CURRENT_DATE, p_Date_of_Birth))::INTEGER;
$$;

-- A.2 Calculate_Days_Remaining
CREATE OR REPLACE FUNCTION API_INTERNAL.Calculate_Days_Remaining(p_Expiration_Date DATE)
RETURNS INTEGER LANGUAGE SQL STABLE STRICT AS $$
    SELECT GREATEST(p_Expiration_Date - CURRENT_DATE, 0);
$$;

-- A.3 Is_Document_Valid
CREATE OR REPLACE FUNCTION API_INTERNAL.Is_Document_Valid(
    p_Expiration_Date DATE, p_Document_Status VARCHAR
)
RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
    SELECT COALESCE(
        p_Expiration_Date >= CURRENT_DATE AND p_Document_Status = 'Valid',
        FALSE
    );
$$;

-- A.4 Is_Permit_Valid
CREATE OR REPLACE FUNCTION API_INTERNAL.Is_Permit_Valid(
    p_Valid_From DATE, p_Valid_Until DATE, p_Permit_Status VARCHAR
)
RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
    SELECT COALESCE(
        p_Valid_From <= CURRENT_DATE
        AND p_Valid_Until >= CURRENT_DATE
        AND p_Permit_Status = 'Valid',
        FALSE
    );
$$;

-- A.5 Has_Active_Restriction
CREATE OR REPLACE FUNCTION API_INTERNAL.Has_Active_Restriction(
    p_Foreigner_ID BIGINT
)
RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
    SELECT EXISTS (
        SELECT 1 FROM API_INTERNAL.Active_Restrictions AS ARestriction
        WHERE ARestriction.Foreigner_ID = p_Foreigner_ID
    );
$$;

-- A.6 Validate_Permit_Duration
CREATE OR REPLACE FUNCTION API_INTERNAL.Validate_Permit_Duration(
    p_Valid_From DATE, p_Valid_Until DATE, p_Max_Allowed_Days INTEGER
)
RETURNS BOOLEAN LANGUAGE SQL IMMUTABLE AS $$
    SELECT COALESCE(
        p_Valid_Until >= p_Valid_From
        AND p_Max_Allowed_Days > 0
        AND p_Valid_Until - p_Valid_From + 1 <= p_Max_Allowed_Days,
        FALSE
    );
$$;
