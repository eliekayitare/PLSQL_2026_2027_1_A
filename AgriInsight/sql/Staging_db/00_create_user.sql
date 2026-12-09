-- =====================================================================
-- 00_create_user.sql  –  create the AHS_STG schema (Oracle user)
--
-- Run ONCE as an administrator (SYSTEM, or ADMIN on Autonomous DB),
-- connected to the pluggable database (PDB), e.g. FREEPDB1 on Oracle 23ai
-- Free or XEPDB1 on Oracle 21c XE. Not to CDB$ROOT.
--
-- In SQL Developer: open this file, connect as SYSTEM, press F5
-- (Run Script). You will be asked for the new user's password.
-- Password for new user AHS_STG: =====================================================================
SET VERIFY OFF
ACCEPT stg_pwd CHAR PROMPT 'Mugisha@123.' HIDE

CREATE USER AHS_STG IDENTIFIED BY "&stg_pwd"
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SEQUENCE TO AHS_STG;

-- Optional read-only role for analysts (grant SELECT on the tables after install,
-- see 05_grants_readonly.sql)
CREATE ROLE AHS_STG_READ;

PROMPT User AHS_STG created. Now connect as AHS_STG and run install.sql.
