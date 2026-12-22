-- ============================================
-- Q.1 - SET USER PASSWORD
-- ============================================
-- 1) Backend folder (password: 12-256 characters):
--      $env:FNMS_NEW_PASSWORD = 'NewPassword123'; node scripts/hash-password.js; Remove-Item Env:FNMS_NEW_PASSWORD
-- 2) psql -d fnms -v staff_id=12 -v hash='<output of step 1>' -f database/queries/set_user_password.sql

\set ON_ERROR_STOP on

\if :{?staff_id}
\else
    \echo 'Usage: psql -d fnms -v staff_id=<id> -v hash=<scrypt hash> -f set_user_password.sql'
    \quit
\endif

\if :{?hash}
\else
    \echo 'Missing -v hash=<scrypt hash>. Generate it with Backend/scripts/hash-password.js'
    \quit
\endif

SELECT :'hash' ~ '^scrypt\$v1\$16384\$8\$1\$[A-Za-z0-9_-]+\$[A-Za-z0-9_-]+$' AS valid_hash
\gset

\if :valid_hash
\else
    \echo 'The hash is not in the application format (scrypt$v1$...). Nothing changed.'
    \quit
\endif

WITH AUpdated AS (
    UPDATE APP_INTERNAL.System_Users AS AStaff
    SET Password_Hash = :'hash'
    WHERE AStaff.Staff_ID = :'staff_id'::BIGINT
    RETURNING AStaff.Staff_ID
)
SELECT COUNT(*) = 1 AS updated FROM AUpdated
\gset

\if :updated
    \echo 'Password updated for staff' :staff_id
\else
    \echo 'Staff ID' :staff_id 'not found. Nothing changed.'
\endif
