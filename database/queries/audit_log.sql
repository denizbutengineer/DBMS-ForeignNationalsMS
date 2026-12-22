-- ============================================
-- Q.12 - AUDIT LOG
-- ============================================
-- Latest queries, identical queries of one officer in the same minute shown once with a count.
--   psql -d fnms -f database/queries/audit_log.sql
--   psql -d fnms -v staff_id=16 -v limit=100 -f database/queries/audit_log.sql

\set ON_ERROR_STOP on

\if :{?staff_id}
\else
    \set staff_id ''
\endif

\if :{?limit}
\else
    \set limit 50
\endif

SELECT
    ALog.Staff_ID,
    AStaff.Role,
    MIN(ALog.Query_Sequence_No) AS First_Sequence_No,
    MAX(ALog.Query_Sequence_No) AS Last_Sequence_No,
    MAX(ALog.Execution_Timestamp) AS Last_Executed_At,
    COUNT(*) AS Repeat_Count,
    LEFT(REGEXP_REPLACE(ALog.Executed_SQL_Query, '\s+', ' ', 'g'), 120) AS Query
FROM APP_INTERNAL.System_Query_Logs AS ALog
INNER JOIN APP_INTERNAL.System_Users AS AStaff
    ON AStaff.Staff_ID = ALog.Staff_ID
WHERE :'staff_id' = '' OR ALog.Staff_ID = NULLIF(:'staff_id', '')::BIGINT
GROUP BY ALog.Staff_ID, AStaff.Role, ALog.Executed_SQL_Query, DATE_TRUNC('minute', ALog.Execution_Timestamp)
ORDER BY Last_Executed_At DESC, Last_Sequence_No DESC
LIMIT :'limit'::INTEGER;
