SET LINESIZE 160
SET PAGESIZE 100

COLUMN session_user FORMAT A25
COLUMN grantee FORMAT A25
COLUMN table_name FORMAT A35
COLUMN privilege FORMAT A25

PROMPT 1. SESSION USER

SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS session_user
FROM dual;

PROMPT 2. VISIBLE PRIVILEGES ON TAXI_PROJECT OBJECTS

SELECT grantee, table_name, privilege
FROM all_tab_privs
WHERE table_schema = 'TAXI_PROJECT'
  AND (
      grantee IN (USER, 'PUBLIC')
      OR grantee IN (SELECT role FROM session_roles)
  )
ORDER BY table_name, grantee, privilege;

PROMPT 3. SELECTED BROAD SYSTEM PRIVILEGES

SELECT privilege
FROM session_privs
WHERE privilege IN (
    'SELECT ANY TABLE',
    'INSERT ANY TABLE',
    'UPDATE ANY TABLE',
    'DELETE ANY TABLE',
    'EXECUTE ANY PROCEDURE',
    'ALTER ANY PROCEDURE'
)
ORDER BY privilege;