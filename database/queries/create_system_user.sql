-- ============================================
-- Q.4 - CREATE SYSTEM USER
-- ============================================
-- Roles: Admin, Border Police, Migration Officer, Official. Login stays disabled until a password is set.
--   psql -d fnms -v first_name=Ayse -v last_name=Yilmaz -v role='Border Police' -v department='Border Control' -f database/queries/create_system_user.sql

\set ON_ERROR_STOP on

\if :{?first_name}
\else
    \echo 'Usage: psql -d fnms -v first_name=<name> -v last_name=<surname> -v role=<role> [-v department=<dept>] -f create_system_user.sql'
    \quit
\endif

\if :{?department}
\else
    \set department ''
\endif

INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Department, Role, Password_Hash)
VALUES (:'first_name', :'last_name', NULLIF(:'department', ''), :'role', '!DISABLED_LOGIN')
RETURNING Staff_ID, First_Name, Last_Name, Department, Role;

\echo 'Login is disabled. Set a password with set_user_password.sql.'
