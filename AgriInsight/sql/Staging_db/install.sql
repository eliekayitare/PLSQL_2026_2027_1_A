-- =====================================================================
-- install.sql  –  build the whole AHS_STG staging schema
-- Connect as AHS_STG in SQL Developer, open this file and press F5
-- (Run Script). Keep all .sql files in the same folder.
-- =====================================================================
SET SERVEROUTPUT ON
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

PROMPT ==== 01 control tables and package ====
@@01_control_tables.sql
PROMPT ==== 02 staging tables ====
@@02_staging_tables.sql
PROMPT ==== 03 reference tables ====
@@03_reference_tables.sql
PROMPT ==== 04 views ====
@@04_views.sql

WHENEVER SQLERROR CONTINUE
PROMPT ==== objects with errors (should list nothing) ====
SELECT object_type, object_name, status FROM user_objects WHERE status <> 'VALID';
PROMPT ==== tables ====
SELECT table_name FROM user_tables ORDER BY table_name;
PROMPT Install finished.
