-- 00_run_all.sql
-- run this as the kigali user (F5 in sql developer). it creates everything in order.
-- open it from inside the sql folder or the @@ paths wont be found
-- after this run 11_demo_and_tests.sql
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

@@01_create_tables.sql
@@02_reference_data.sql
@@03_staging.sql
@@04_core_pkgs.sql
@@05_triggers.sql
@@06_load_pkg.sql
@@07_business_pkgs.sql
@@08_predict_pkg.sql
@@09_views.sql
@@10_ui_pkg.sql

PROMPT Checking for invalid objects (this list should be empty):
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID' ORDER BY 1, 2;
