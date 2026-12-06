/* =====================================================================
   00_setup_as_system.sql
   RUN AS: SYSTEM, connected to XEPDB1 (NOT as remit_app)
   Purpose: create the two database users used by the project.
     remit_app : owns all tables, packages and triggers
     remit_ai  : READ-ONLY user used by the AI feature. It can only
                 SELECT from the views remit_app grants it (script 07),
                 so the AI can never change data.
   Safe to run again: existing users are kept.
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  PROCEDURE create_user_if_missing(p_user VARCHAR2, p_pwd VARCHAR2) IS
    v_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM dba_users WHERE username = UPPER(p_user);
    IF v_n = 0 THEN
      EXECUTE IMMEDIATE 'CREATE USER ' || p_user || ' IDENTIFIED BY "' || p_pwd ||
                        '" DEFAULT TABLESPACE users QUOTA UNLIMITED ON users';
      DBMS_OUTPUT.PUT_LINE('Created user ' || p_user);
    ELSE
      DBMS_OUTPUT.PUT_LINE('User ' || p_user || ' already exists - kept');
    END IF;
  END;
BEGIN
  create_user_if_missing('remit_app', 'Remit2026');
  create_user_if_missing('remit_ai',  'RemitAI2026');
END;
/

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE, CREATE SYNONYM,
      CREATE JOB TO remit_app;
ALTER USER remit_app QUOTA UNLIMITED ON users;

-- The AI user may only log in. SELECT rights on views come from remit_app.
GRANT CREATE SESSION TO remit_ai;

-- Folder that holds rpw_raw_part00.csv ... rpw_raw_part03.csv
CREATE OR REPLACE DIRECTORY rpw_dir AS 'C:\rpw_data';
GRANT READ, WRITE ON DIRECTORY rpw_dir TO remit_app;
