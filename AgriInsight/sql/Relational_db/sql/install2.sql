-- =====================================================================
-- install.sql  -  build the AgriInsight Rwanda database layer
-- Connect as AGRI in SQL Developer, open this file from the extracted folder
-- (not from inside the zip) and press F5. All .sql files must be in one folder.
-- Prerequisites: 00_create_users.sql (as SYSTEM), 01_grant_staging_to_agri.sql (as AHS_STG).
-- =====================================================================
SET SERVEROUTPUT ON
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

PROMPT ==== 02 tables ====
@@02_tables.sql
PROMPT ==== 03 package specifications ====
@@03_package_specs.sql
PROMPT ==== 04 views ====
@@04_views.sql

-- PL/SQL compile errors do not stop a script, so they are listed at the end instead
WHENEVER SQLERROR CONTINUE
PROMPT ==== 05 package bodies ====
@@05_package_bodies.sql
PROMPT ==== 06 stamp and audit triggers ====
@@06_triggers_generated.sql
PROMPT ==== 07 business triggers ====
@@07_triggers_business.sql
PROMPT ==== 08 seed data ====
@@08_seed.sql
PROMPT ==== 09 grants to AGRI_APP ====
@@09_grants_app.sql
PROMPT ==== 11 dashboard package (website) ====
@@11_dashboard_pkg.sql

PROMPT ==== recompile ====
BEGIN
    DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE);
END;
/

PROMPT ==== objects (expect TABLE 21, VIEW 6, PACKAGE 9, PACKAGE BODY 9, TRIGGER 28, SEQUENCE 2) ====
SELECT object_type, COUNT(*) AS objects,
       SUM(CASE WHEN status <> 'VALID' THEN 1 ELSE 0 END) AS invalid
FROM   user_objects
WHERE  object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'PACKAGE BODY', 'TRIGGER', 'SEQUENCE')
GROUP  BY object_type ORDER BY object_type;

PROMPT ==== compile errors (should return no rows) ====
SELECT name, type, line, position, text FROM user_errors ORDER BY name, type, sequence;

PROMPT Install finished. Next: run 10_initial_load.sql, then 90_tests.sql.
