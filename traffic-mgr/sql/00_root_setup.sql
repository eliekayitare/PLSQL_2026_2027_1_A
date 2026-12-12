-- =============================================================================
-- 00_root_setup.sql
-- Connect as SYS to CDB root: localhost:1521/FREE
-- Creates: common user, project PDB, app schema, grants, directory
-- =============================================================================

-- 0. Enough scheduler slaves for 8 workers + scaler + health + replay + root reconciler
ALTER SYSTEM SET job_queue_processes=20 SCOPE=BOTH;

-- 1. Common user for cross-CDB operations (creates/drops replica PDBs)
CREATE USER C##TM_OPS IDENTIFIED BY "ChangeMe_123" CONTAINER=ALL;
GRANT CREATE SESSION          TO C##TM_OPS CONTAINER=ALL;
GRANT CREATE PLUGGABLE DATABASE TO C##TM_OPS CONTAINER=ALL;
GRANT CREATE JOB              TO C##TM_OPS CONTAINER=ALL;
GRANT SYSOPER                 TO C##TM_OPS CONTAINER=ALL;
GRANT SELECT ON CDB_PDBS      TO C##TM_OPS CONTAINER=ALL;
GRANT EXECUTE ON DBMS_SCHEDULER TO C##TM_OPS CONTAINER=ALL;

-- 2. Project PDB (cloned from PDB$SEED)
CREATE PLUGGABLE DATABASE TM_PRIMARY
  ADMIN USER TM_PDB_ADMIN IDENTIFIED BY "ChangeMe_123"
  FILE_NAME_CONVERT=(
    '/opt/oracle/oradata/FREE/pdbseed/',
    '/opt/oracle/oradata/FREE/TM_PRIMARY/'
  );
ALTER PLUGGABLE DATABASE TM_PRIMARY OPEN;
ALTER PLUGGABLE DATABASE TM_PRIMARY SAVE STATE;

-- 3. Switch into TM_PRIMARY and create app schema
ALTER SESSION SET CONTAINER = TM_PRIMARY;

CREATE USER TM IDENTIFIED BY "ChangeMe_123"
  DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP
  QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE,
      CREATE DATABASE LINK, CREATE JOB, CREATE MINING MODEL
  TO TM;

GRANT EXECUTE ON SYS.DBMS_DATA_MINING  TO TM;
GRANT EXECUTE ON SYS.DBMS_SCHEDULER    TO TM;
GRANT EXECUTE ON SYS.UTL_HTTP          TO TM;
GRANT EXECUTE ON SYS.DBMS_LOCK         TO TM;
GRANT EXECUTE ON SYS.DBMS_OUTPUT       TO TM;
GRANT SELECT  ON SYS.V_$MYSTAT         TO TM;
GRANT SELECT  ON SYS.V_$STATNAME       TO TM;
GRANT SELECT  ON SYS.ALL_MINING_MODELS TO TM;

-- 4. Directory for CSV files mounted at /opt/oracle/tmdata in the container
CREATE OR REPLACE DIRECTORY TM_DATA_DIR AS '/opt/oracle/tmdata';
GRANT READ, WRITE ON DIRECTORY TM_DATA_DIR TO TM;

-- =============================================================================
-- Day-one validation checks (run manually after setup)
-- =============================================================================
-- SELECT log_mode FROM v$database;                       -- must be ARCHIVELOG
-- CREATE PLUGGABLE DATABASE TM_TEST FROM TM_PRIMARY;     -- must succeed
-- DROP PLUGGABLE DATABASE TM_TEST INCLUDING DATAFILES;
-- SELECT COUNT(*) FROM cdb_pdbs WHERE con_name LIKE 'TM_%'; -- verify PDB limit
