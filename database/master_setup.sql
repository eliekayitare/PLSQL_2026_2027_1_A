-- =====================================================================
-- HumanCare Africa | master_setup.sql
-- Run in SQL*Plus / SQLcl / SQL Developer (as script, F5) CONNECTED AS hca_owner, from the database/ folder:
--     cd database
--     sqlplus hca_owner/<password>@//localhost:1521/FREEPDB1 @master_setup.sql
-- Prerequisite (once, as DBA): @security/01_accounts_and_grants.sql
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON
WHENEVER SQLERROR CONTINUE

PROMPT == 1. Tables
@@tables/01_create_tables.sql
PROMPT == 2. Indexes
@@indexes/01_indexes.sql
PROMPT == 3. Reference data
@@tables/02_seed_reference_data.sql
PROMPT == 4. Packages (order matters)
@@packages/01_pkg_exceptions.sql
@@packages/02_pkg_security.sql
@@packages/03_pkg_audit.sql
@@packages/04_pkg_assist.sql
@@packages/05_pkg_reports.sql
@@packages/06_pkg_data_clean.sql
@@packages/07_pkg_session.sql
@@packages/08_pkg_synth.sql
PROMPT == 5. Standalone procedures and functions
@@procedures/01_procedures.sql
@@functions/01_functions.sql
PROMPT == 6. Triggers
@@triggers/01_trg_audit.sql
@@triggers/02_trg_access_guards.sql
@@triggers/03_trg_duplicate_assistance.sql
@@triggers/04_trg_request_status.sql
@@triggers/05_trg_unmet_alert.sql
@@triggers/06_trg_referral_closure.sql
PROMPT == 7. Views
@@views/01_views.sql
@@views/02_admin_views.sql
PROMPT == 8. Demo users (synthetic identities)
@@tables/03_seed_demo_users.sql
PROMPT == 9. Grants to application accounts
@@security/02_object_grants.sql
PROMPT == 10. Compile status (must list nothing)
COLUMN name FORMAT A32
COLUMN type FORMAT A14
COLUMN text FORMAT A80
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;
SELECT object_name, object_type, status FROM user_objects WHERE status <> 'VALID';
PROMPT Setup finished. Next: load UNHCR data (data_processing/run_pipeline.py), then
PROMPT   EXEC pkg_synth.generate(300);   -- synthetic operational demo data
