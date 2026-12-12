-- =====================================================================
-- JailWatch | 11_run_load.sql (run as JAILWATCH)
--
-- This script loads data from jdi_full_data.csv into the database.
-- It moves the data through staging, checks and loads valid records
-- into the main tables, then displays a report of loaded and rejected
-- records.
--
-- The process may take a few minutes because the file contains about
-- 2.6 million rows.
--
-- Before running:
-- Copy jdi_full_data.csv into the JW_DATA_DIR folder.
-- Check the README section "Put the data file in place" for instructions.
-- =====================================================================

-- Enable output messages and display execution time.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON

-- Log in using the administrator account.
EXEC jw_app.login('jw_admin');

-- Load the CSV file using the external table method (default).
EXEC jw_app.run_jdi_load;

-- If you already loaded the data into STG_JDI_RAW using SQL*Loader,
-- use the command below instead of the default loading command.
-- EXEC jw_app.run_jdi_load(p_stage => FALSE);

-- Update database statistics after loading the large dataset.
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(USER);

-- Stop displaying execution time.
SET TIMING OFF