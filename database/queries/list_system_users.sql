-- ============================================
-- Q.5 - LIST SYSTEM USERS
-- ============================================
--   psql -d fnms -f database/queries/list_system_users.sql
--   psql -d fnms -v role='Border Police' -f database/queries/list_system_users.sql

\set ON_ERROR_STOP on

\if :{?role}
\else
    \set role ''
\endif

SELECT
    AStaff.Staff_ID,
    AStaff.First_Name,
    AStaff.Last_Name,
    AStaff.Department,
    AStaff.Role,
    AStaff.Password_Hash LIKE 'scrypt$%' AS Login_Enabled,
    MAX(ALog.Execution_Timestamp) AS Last_Activity,
    COUNT(ALog.Query_Sequence_No) AS Logged_Queries
FROM APP_INTERNAL.System_Users AS AStaff
LEFT JOIN APP_INTERNAL.System_Query_Logs AS ALog
    ON ALog.Staff_ID = AStaff.Staff_ID
WHERE :'role' = '' OR AStaff.Role = :'role'
GROUP BY AStaff.Staff_ID
ORDER BY AStaff.Role, AStaff.Staff_ID;
