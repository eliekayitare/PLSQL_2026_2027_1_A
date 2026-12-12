-- 00_setup_as_system.sql
-- Kigali building stock project - Karengera Fred 28372, INSY 8311
-- run ONCE as system on XEPDB1. makes the kigali user, the directory for
-- the csv file and a read only user for the AI part (kigali_ai).
-- NOTE: change C:\kigali_data to the folder where you put kigali_buildings.csv

-- uncomment if you are connected to XE and not XEPDB1
-- ALTER SESSION SET CONTAINER = XEPDB1;

-- project user
CREATE USER kigali IDENTIFIED BY kigali123
  DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SEQUENCE, CREATE TYPE TO kigali;

-- folder with the csv (change path)
CREATE OR REPLACE DIRECTORY kb_data_dir AS 'C:\kigali_data';
GRANT READ, WRITE ON DIRECTORY kb_data_dir TO kigali;

-- AI user, read only. the select grants are in 09_views.sql
CREATE USER kigali_ai IDENTIFIED BY ai_read_only;
GRANT CREATE SESSION TO kigali_ai;

-- now connect as kigali and run 00_run_all.sql
