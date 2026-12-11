/* =====================================================================
   Kliniki360 - 00_setup_user.sql
   Requires a DBA account (creates users and a directory object).

   Creates the application schema KLINIKI and gives it the privileges it
   needs for tables, PL/SQL, triggers, views and the external table.
   ===================================================================== */

-- 1. Application schema (owns all tables, packages and triggers)
CREATE USER kliniki IDENTIFIED BY "Kliniki#2026"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE VIEW,
      CREATE PROCEDURE,
      CREATE TRIGGER,
      CREATE SEQUENCE,
      CREATE TYPE,
      CREATE JOB
TO kliniki;

-- 2. Directory object for the raw CSV files read by the external tables
--    (a folder on the database server).
CREATE OR REPLACE DIRECTORY kliniki_data_dir AS '/opt/oracle/kliniki_data';
GRANT READ, WRITE ON DIRECTORY kliniki_data_dir TO kliniki;

-- 3. Read-only account for the AI feature (rule 9).
--    It only receives SELECT on views, never on tables.
CREATE USER kliniki_ai IDENTIFIED BY "KlinikiAI#2026";
GRANT CREATE SESSION TO kliniki_ai;

-- Passwords are hashed with the built-in STANDARD_HASH: no extra grant needed.
