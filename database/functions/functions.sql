
-- ============================================
-- A - API INTERNAL FUNCTIONS
-- ============================================


-- ===============================
-- A.1 - CALCULATE AGE
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Calculate_Age(
    p_Date_of_Birth DATE
)
RETURNS INTEGER
LANGUAGE SQL
STABLE
AS $$
    SELECT EXTRACT(
        YEAR FROM AGE(CURRENT_DATE, p_Date_of_Birth)
    )::INTEGER;
$$;



-- ===============================
-- A.2 - CALCULATE DAYS REMAINING
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Calculate_Days_Remaining(
    p_Expiration_Date DATE
)
RETURNS INTEGER
LANGUAGE SQL
STABLE
AS $$
    SELECT GREATEST(
        p_Expiration_Date - CURRENT_DATE,
        0
    );
$$;


-- ===============================
-- A.3 - IS DOCUMENT VALID
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Is_Document_Valid(
    p_Expiration_Date DATE,
    p_Document_Status VARCHAR
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT COALESCE(
        p_Expiration_Date >= CURRENT_DATE
        AND p_Document_Status = 'Valid',
        FALSE
    );
$$;


-- ===============================
-- A.4 - IS PERMIT VALID
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Is_Permit_Valid(
    p_Valid_From DATE,
    p_Valid_Until DATE,
    p_Permit_Status VARCHAR
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT COALESCE(
        p_Valid_From <= CURRENT_DATE
        AND p_Valid_Until >= CURRENT_DATE
        AND p_Permit_Status = 'Valid',
        FALSE
    );
$$;



-- ===============================
-- A.5 - HAS ACTIVE RESTRICTION
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Has_Active_Restriction(
    p_Foreigner_ID BIGINT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM API_INTERNAL.Active_Restrictions AS ARestriction
        WHERE ARestriction.Foreigner_ID = p_Foreigner_ID
    );
$$;


-- ===============================
-- A.6 - VALIDATE PERMIT DURATION
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Validate_Permit_Duration(
    p_Valid_From DATE,
    p_Valid_Until DATE,
    p_Max_Allowed_Days INTEGER
)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
AS $$
    SELECT COALESCE(
        p_Valid_Until >= p_Valid_From
        AND p_Max_Allowed_Days > 0
        AND (
            p_Valid_Until - p_Valid_From + 1
        ) <= p_Max_Allowed_Days,
        FALSE
    );
$$;



-- ===============================
-- A.7 - HAS RESTRICTION ON DATE
-- ===============================

CREATE OR REPLACE FUNCTION API_INTERNAL.Has_Restriction_On_Date(
    p_Foreigner_ID BIGINT,
    p_Date DATE
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM RELATION.Subjected_To AS ASubjectedTo
        INNER JOIN ENTITY.Restrictions AS ARestriction
            ON ARestriction.Restriction_Decision_No =
               ASubjectedTo.Restriction_Decision_No
        WHERE ASubjectedTo.Foreigner_ID = p_Foreigner_ID
          AND ARestriction.Imposed_Date <= p_Date
          AND (
              ARestriction.Expiry_Date IS NULL
              OR ARestriction.Expiry_Date >= p_Date
          )
    );
$$;
