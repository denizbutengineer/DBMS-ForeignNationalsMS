-- ============================================
-- Q.10 - OFFICER ACTIVITY
-- ============================================
-- Border movements and logged queries per officer over the last N days.
--   psql -d fnms -f database/queries/officer_activity.sql
--   psql -d fnms -v days=30 -f database/queries/officer_activity.sql

\set ON_ERROR_STOP on

\if :{?days}
\else
    \set days 7
\endif

SELECT AActivity.*
FROM (
SELECT
    AStaff.Staff_ID,
    AStaff.First_Name,
    AStaff.Last_Name,
    AStaff.Role,
    (
        SELECT COUNT(*)
        FROM RELATION.Records_Entry AS AEntry
        INNER JOIN ENTITY.Travel_Records AS ATR ON ATR.Travel_Record_ID = AEntry.Travel_Record_ID
        WHERE AEntry.Staff_ID = AStaff.Staff_ID
          AND ATR.Entry_Date_Time >= CURRENT_DATE - :'days'::INTEGER
    ) AS Entries,
    (
        SELECT COUNT(*)
        FROM RELATION.Records_Exit AS AExit
        INNER JOIN ENTITY.Travel_Records AS ATR ON ATR.Travel_Record_ID = AExit.Travel_Record_ID
        WHERE AExit.Staff_ID = AStaff.Staff_ID
          AND ATR.Exit_Date_Time >= CURRENT_DATE - :'days'::INTEGER
    ) AS Exits,
    (
        SELECT COUNT(*)
        FROM RELATION.Updates AS AUpdate
        WHERE AUpdate.Staff_ID = AStaff.Staff_ID
    ) AS Foreigners_Updated_Ever,
    (
        SELECT COUNT(*)
        FROM APP_INTERNAL.System_Query_Logs AS ALog
        WHERE ALog.Staff_ID = AStaff.Staff_ID
          AND ALog.Execution_Timestamp >= CURRENT_DATE - :'days'::INTEGER
    ) AS Logged_Queries
FROM APP_INTERNAL.System_Users AS AStaff
) AS AActivity
ORDER BY AActivity.Entries + AActivity.Exits DESC, AActivity.Logged_Queries DESC, AActivity.Staff_ID;
