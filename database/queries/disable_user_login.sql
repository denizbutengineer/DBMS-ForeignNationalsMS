-- ============================================
-- Q.3 - DISABLE USER LOGIN
-- ============================================
-- Keeps the user and its history; only sign-in is blocked. Re-enable with set_user_password.sql.
--   psql -d fnms -v staff_id=12 -f database/queries/disable_user_login.sql

\set ON_ERROR_STOP on

\if :{?staff_id}
\else
    \echo 'Usage: psql -d fnms -v staff_id=<id> -f disable_user_login.sql'
    \quit
\endif

WITH AUpdated AS (
    UPDATE APP_INTERNAL.System_Users AS AStaff
    SET Password_Hash = '!DISABLED_LOGIN'
    WHERE AStaff.Staff_ID = :'staff_id'::BIGINT
    RETURNING AStaff.Staff_ID
)
SELECT COUNT(*) = 1 AS updated FROM AUpdated
\gset

\if :updated
    \echo 'Login disabled for staff' :staff_id
\else
    \echo 'Staff ID' :staff_id 'not found. Nothing changed.'
\endif
