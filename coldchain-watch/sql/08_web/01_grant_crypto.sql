-- Phase 8 Part A, step 1.  Run as SYSTEM_XEPDB1 (connected to XEPDB1), F5.
-- Lets the coldchain user hash passwords inside PL/SQL.
GRANT EXECUTE ON SYS.DBMS_CRYPTO TO coldchain;

-- Check: must show 1 row, EXECUTE
SELECT grantee, table_name, privilege
FROM   dba_tab_privs
WHERE  grantee = 'COLDCHAIN' AND table_name = 'DBMS_CRYPTO';
