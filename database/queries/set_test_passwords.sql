-- ============================================
-- Q.2 - SET TEST PASSWORDS (LOCAL TESTING ONLY)
-- ============================================
-- Gives the first staff member of each role the password TestPassword123.
-- Never run on a shared or production database: the hash below is public.
--   psql -d fnms -f database/queries/set_test_passwords.sql

\set ON_ERROR_STOP on

WITH ATargets AS (
    SELECT MIN(AStaff.Staff_ID) AS Staff_ID
    FROM APP_INTERNAL.System_Users AS AStaff
    GROUP BY AStaff.Role
)
UPDATE APP_INTERNAL.System_Users AS AStaff
SET Password_Hash = 'scrypt$v1$16384$8$1$DQhsJCQvC1_OF2IdcemJhg$E7pBLiFvOXuSJ2yQDVErp2RaRx73T2TfpDnKLgo6-Gfb8WLkoh3PfAQzguP4Xk-sWEMrYhQ7tFULegi1TFpHjw'
FROM ATargets
WHERE AStaff.Staff_ID = ATargets.Staff_ID
RETURNING AStaff.Staff_ID, AStaff.Role, AStaff.First_Name, AStaff.Last_Name;

\echo 'Password for the staff above: TestPassword123'
