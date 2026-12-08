-- =============================================================================
-- install.sql  - installs the whole CCRS schema. Run as CCRS after 00_setup_users.sql:
--   sqlplus ccrs/Ccrs2026@localhost:1521/XEPDB1 @install.sql
-- =============================================================================
set echo off feedback off define off serveroutput on size unlimited
whenever sqlerror continue
prompt == 01 tables          ==
@@01_tables.sql
prompt == 02 staging         ==
@@02_staging.sql
prompt == 03 errors/security ==
@@03_err_sec_pkg.sql
prompt == 04 triggers        ==
@@04_triggers.sql
prompt == 05 reference data  ==
@@05_reference_data.sql
prompt == 06 load package    ==
@@06_load_pkg.sql
prompt == 07 complaint api   ==
@@07_complaint_api.sql
prompt == 08 admin api       ==
@@08_admin_api.sql
prompt == 09 views           ==
@@09_views.sql
prompt == 10 forecast        ==
@@10_forecast_pkg.sql
prompt == 11 AI package (as CCRS_AI) ==
connect ccrs_ai/CcrsAi2026@localhost:1521/XEPDB1
@@11_ai_ask_pkg.sql
select object_name, status from user_objects;
select line, text from user_errors order by sequence;
connect ccrs/Ccrs2026@localhost:1521/XEPDB1
set serveroutput on size unlimited
prompt == 12 app package     ==
@@12_app_pkg.sql
prompt == 13 jobs            ==
@@13_jobs.sql
set feedback on
prompt == compile errors (should be none) ==
column name format a28
column text format a90
select name, line, substr(text, 1, 90) text from user_errors order by name, sequence;
