-- ============================================
-- Q.11 - EXPIRE OUTDATED STATUSES
-- ============================================
-- Manual run of B.9 (no daily schedule without pg_cron). Safe to run any number of times.
--   psql -d fnms -f database/queries/expire_statuses.sql

\set ON_ERROR_STOP on

CALL API_INTERNAL.Expire_Outdated_Statuses();
