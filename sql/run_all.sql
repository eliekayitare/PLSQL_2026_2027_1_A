/* =====================================================================
   run_all.sql   RUN AS: remit_app  (in SQL Developer press F5)
   Builds the whole system from zero, in order.
   Before this: run 00_setup_as_system.sql ONCE as SYSTEM, and put
   rpw_raw_part00.csv ... rpw_raw_part03.csv in C:\rpw_data
   ===================================================================== */
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

@@01_tables.sql
@@02_staging.sql
@@03_core_packages.sql
@@04_triggers.sql
@@05_etl_pkg.sql
@@06_forecast_pkg.sql
@@07_business_packages.sql
@@08_views.sql
@@09_seed_data.sql
@@10_run_load.sql
@@11_demo_tests.sql

-- Anything that did not compile shows here (should be no rows)
SELECT object_type, object_name, status FROM user_objects WHERE status <> 'VALID';
