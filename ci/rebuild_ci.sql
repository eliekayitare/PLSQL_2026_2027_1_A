-- rebuild_ci.sql: rebuilds the project in a fresh Oracle XE (GitHub Actions).
-- Same order as on the laptop: SYSTEM setup, 01-14, 15 as SYSTEM, 16-19b.
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 200
SET TRIMSPOOL ON
WHENEVER SQLERROR CONTINUE
SPOOL /tmp/ci_log.txt

PROMPT ===== SYSTEM: owner, directory and grants =====
CONNECT system/AUCA2025@//localhost:1521/XEPDB1
CREATE USER final_project IDENTIFIED BY AUCA2025;
GRANT CONNECT, RESOURCE TO final_project;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE SEQUENCE, CREATE TRIGGER TO final_project;
GRANT UNLIMITED TABLESPACE TO final_project;
CREATE OR REPLACE DIRECTORY comtrade_dir AS '/opt/oracle/comtrade';
GRANT READ, WRITE ON DIRECTORY comtrade_dir TO final_project;

PROMPT ===== FINAL_PROJECT: scripts 01 to 14 =====
CONNECT final_project/AUCA2025@//localhost:1521/XEPDB1
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
@/tmp/proj/01_create_data_tables.sql
@/tmp/proj/02_create_user_tables.sql
@/tmp/proj/03_create_staging.sql
@/tmp/proj/04_seed_roles_users.sql
@/tmp/proj/05_profile_staging.sql
@/tmp/proj/06_access_and_load_pkg.sql
@/tmp/proj/07_run_load.sql
@/tmp/proj/08_continents.sql
@/tmp/proj/09_actions_pkg.sql
@/tmp/proj/10_test_rules.sql
@/tmp/proj/11_triggers.sql
@/tmp/proj/12_test_triggers.sql
@/tmp/proj/13_views.sql
@/tmp/proj/14_predictions.sql

PROMPT ===== SYSTEM: script 15 (chatbot user) =====
CONNECT system/AUCA2025@//localhost:1521/XEPDB1
SET DEFINE OFF
SET SQLBLANKLINES ON
@/tmp/proj/15_create_chatbot_user.sql

PROMPT ===== FINAL_PROJECT: scripts 16, 18, 19, 19b =====
CONNECT final_project/AUCA2025@//localhost:1521/XEPDB1
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
@/tmp/proj/16_app_views_and_grants.sql
@/tmp/proj/18_self_registration.sql
@/tmp/proj/19_automatic_actions.sql
@/tmp/proj/19b_test_alert_status_fill.sql

PROMPT ===== CHECKS =====
SET HEADING OFF
SET FEEDBACK OFF
SELECT 'INVALID_OBJECTS=' || COUNT(*) FROM user_objects WHERE status <> 'VALID';
SELECT 'TRADE_RECORDS=' || COUNT(*) FROM trade_records;
SELECT 'WORLD_TOTALS=' || COUNT(*) FROM world_totals;
SELECT 'PREDICTIONS=' || COUNT(*) FROM predictions;
SELECT 'APP_VIEWS=' || COUNT(*) FROM user_views;
PROMPT ===== DONE =====
SPOOL OFF
EXIT
