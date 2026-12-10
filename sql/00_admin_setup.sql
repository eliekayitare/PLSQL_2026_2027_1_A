-- Run ONCE as SYSTEM (python python/run_sql.py --admin sql/00_admin_setup.sql)
-- Creates the project schema and the read-only AI user in the XEPDB1 pluggable database.
ALTER SESSION SET CONTAINER = XEPDB1;

CREATE USER blood_bank IDENTIFIED BY "ChangeMe_123"
  DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO blood_bank;

-- Read-only user used by the "Ask the data" AI. It only gets SELECT on v_ai_* views (see 11_ai_reader.sql)
CREATE USER ai_reader IDENTIFIED BY "ChangeMe_456";
GRANT CREATE SESSION TO ai_reader;
