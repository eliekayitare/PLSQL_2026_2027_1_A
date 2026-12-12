-- =====================================================================
-- JailWatch  |  run_all.sql
-- Fresh install. Connect as JAILWATCH (after 00_setup_as_sys.sql was
-- run as SYS), then run this file with F5 in SQL Developer
-- or:  sqlplus jailwatch/"JailWatch#2026"@localhost:1521/XEPDB1 @sql/run_all.sql
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE

@@01_schema.sql
@@02_seed_reference.sql
@@03_staging.sql
@@04_pkg_errors_security.sql
@@05_pkg_etl.sql
@@06_triggers.sql
@@07_pkg_forecast.sql
@@08_views.sql
@@09_pkg_ai.sql
@@10_pkg_app.sql

PROMPT ---------- objects with compile errors (should be none) ----------
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID' ORDER BY 1, 2;

@@11_run_load.sql
@@12_post_load.sql

PROMPT Install finished. Try:  @sql/13_demo_tests.sql
