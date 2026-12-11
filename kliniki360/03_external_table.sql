/* =====================================================================
   Kliniki360 - 03_external_table.sql
   ssa_mfl.csv is the "SSA MFL" sheet of 00_SSA_MFL_130219.xlsx saved as
   CSV (UTF-8), with the values exactly as in the Excel file: nothing has
   been cleaned. All cleaning happens in PL/SQL (04_kl_load.sql).
   ===================================================================== */

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE stg_facility_ext';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;   -- -942 = table does not exist
END;
/

-- Every column is read as text, so that no row is lost because of a bad
-- value. Checking numbers and formats is the job of the load package.
CREATE TABLE stg_facility_ext (
  raw_country       VARCHAR2(200 CHAR),
  raw_admin1        VARCHAR2(200 CHAR),
  raw_facility_name VARCHAR2(400 CHAR),
  raw_facility_type VARCHAR2(200 CHAR),
  raw_ownership     VARCHAR2(200 CHAR),
  raw_lat           VARCHAR2(50 CHAR),
  raw_long          VARCHAR2(50 CHAR),
  raw_ll_source     VARCHAR2(200 CHAR)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY kliniki_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE     kliniki_data_dir:'ssa_mfl.bad'
    LOGFILE     kliniki_data_dir:'ssa_mfl.log'
    DISCARDFILE kliniki_data_dir:'ssa_mfl.dsc'
    FIELDS CSV WITHOUT EMBEDDED
    MISSING FIELD VALUES ARE NULL
    (
      raw_country       CHAR(200),
      raw_admin1        CHAR(200),
      raw_facility_name CHAR(400),
      raw_facility_type CHAR(200),
      raw_ownership     CHAR(200),
      raw_lat           CHAR(50),
      raw_long          CHAR(50),
      raw_ll_source     CHAR(200)
    )
  )
  LOCATION ('ssa_mfl.csv')
)
REJECT LIMIT UNLIMITED
NOPARALLEL;

-- Rows in the source file (98,745)
SELECT COUNT(*) AS rows_in_file FROM stg_facility_ext;
