-- =====================================================================
-- 00_create_users.sql  –  schema owner and application user
-- Run ONCE as SYSTEM, connected to the PDB (XEPDB1 / FREEPDB1). F5 in SQL Developer.
--
-- AGRI      owns the AgriInsight tables, packages and views (you install as AGRI)
-- AGRI_APP  the account the FastAPI backend connects with. It cannot touch tables
--           directly: it can only run the packages and read the reporting views,
--           so every change goes through the role checks and audit (rule 19).
-- =====================================================================
SET VERIFY OFF
ACCEPT agri_pwd     CHAR PROMPT 'Password for AGRI (schema owner): ' HIDE
ACCEPT agri_app_pwd CHAR PROMPT 'Password for AGRI_APP (backend):  ' HIDE

CREATE USER AGRI IDENTIFIED BY "&agri_pwd"
    DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP QUOTA UNLIMITED ON USERS;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SEQUENCE TO AGRI;

CREATE USER AGRI_APP IDENTIFIED BY "&agri_app_pwd";
GRANT CREATE SESSION TO AGRI_APP;

PROMPT Users AGRI and AGRI_APP created.
PROMPT Next: connect as AHS_STG and run 01_grant_staging_to_agri.sql
