-- ============================================
-- Q.9 - BORDER DAILY REPORT
-- ============================================
-- Dates follow the session time zone (SET timezone = 'Europe/Istanbul' for Turkish days).
--   psql -d fnms -f database/queries/border_daily_report.sql
--   psql -d fnms -v day=2026-08-12 -f database/queries/border_daily_report.sql

\set ON_ERROR_STOP on

\if :{?day}
\else
    SELECT CURRENT_DATE::TEXT AS day
    \gset
\endif

\echo '== Movements by border line on' :day
SELECT
    AMovement.Border_Line,
    COUNT(*) FILTER (WHERE AMovement.Direction = 'Entry') AS Entries,
    COUNT(*) FILTER (WHERE AMovement.Direction = 'Exit') AS Exits
FROM (
    SELECT ATR.Entered_Border_Line AS Border_Line, 'Entry' AS Direction
    FROM ENTITY.Travel_Records AS ATR
    WHERE ATR.Entry_Date_Time::DATE = :'day'::DATE
    UNION ALL
    SELECT ATR.Exit_Border_Line, 'Exit'
    FROM ENTITY.Travel_Records AS ATR
    WHERE ATR.Exit_Date_Time::DATE = :'day'::DATE
) AS AMovement
GROUP BY AMovement.Border_Line
ORDER BY COUNT(*) DESC, AMovement.Border_Line;

\echo '== Movements by officer on' :day
SELECT
    AStaff.Staff_ID,
    AStaff.First_Name,
    AStaff.Last_Name,
    AStaff.Role,
    COUNT(*) FILTER (WHERE AMovement.Direction = 'Entry') AS Entries,
    COUNT(*) FILTER (WHERE AMovement.Direction = 'Exit') AS Exits
FROM (
    SELECT AEntry.Staff_ID, 'Entry' AS Direction
    FROM RELATION.Records_Entry AS AEntry
    INNER JOIN ENTITY.Travel_Records AS ATR ON ATR.Travel_Record_ID = AEntry.Travel_Record_ID
    WHERE ATR.Entry_Date_Time::DATE = :'day'::DATE
    UNION ALL
    SELECT AExit.Staff_ID, 'Exit'
    FROM RELATION.Records_Exit AS AExit
    INNER JOIN ENTITY.Travel_Records AS ATR ON ATR.Travel_Record_ID = AExit.Travel_Record_ID
    WHERE ATR.Exit_Date_Time::DATE = :'day'::DATE
) AS AMovement
INNER JOIN APP_INTERNAL.System_Users AS AStaff ON AStaff.Staff_ID = AMovement.Staff_ID
GROUP BY AStaff.Staff_ID
ORDER BY COUNT(*) DESC, AStaff.Staff_ID;
