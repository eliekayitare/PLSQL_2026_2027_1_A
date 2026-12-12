-- =====================================================================
-- JailWatch  |  03_staging.sql     (run as JAILWATCH)
-- Step 1 of the data load: raw file -> staging, with NO cleaning.
--
--   JDI_EXT      external table reading jdi_full_data.csv directly from
--                directory JW_DATA_DIR (every column is text on purpose,
--                so a bad value can never stop the load).
--   STG_JDI_RAW  normal table that keeps an exact raw copy + row number.
--
-- If you cannot use an external table (e.g. no access to the server
-- folder), load STG_JDI_RAW with SQL*Loader instead:
--     sqlldr jailwatch/"JailWatch#2026"@localhost:1521/XEPDB1 control=sql/loader/stg_jdi_raw.ctl
-- and skip ETL step 'stage' (see 11_run_load.sql).
-- =====================================================================
SET DEFINE OFF

CREATE TABLE jdi_ext (
  state          VARCHAR2(10),
  roster_id      VARCHAR2(100),
  count_date     VARCHAR2(30),
  population     VARCHAR2(30),
  admissions     VARCHAR2(30),
  releases       VARCHAR2(30),
  missing_ind    VARCHAR2(10),
  first_scraped  VARCHAR2(30),
  last_scraped   VARCHAR2(30),
  as_of          VARCHAR2(30)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY jw_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE     jw_data_dir:'jdi_ext.bad'
    LOGFILE     jw_data_dir:'jdi_ext.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    ( state CHAR(10), roster_id CHAR(100), count_date CHAR(30),
      population CHAR(30), admissions CHAR(30), releases CHAR(30),
      missing_ind CHAR(10), first_scraped CHAR(30), last_scraped CHAR(30),
      as_of CHAR(30) )
  )
  LOCATION ('jdi_full_data.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_jdi_raw (
  stg_row_id     NUMBER        CONSTRAINT pk_stg_jdi_raw PRIMARY KEY,
  state          VARCHAR2(10),
  roster_id      VARCHAR2(100),
  count_date     VARCHAR2(30),
  population     VARCHAR2(30),
  admissions     VARCHAR2(30),
  releases       VARCHAR2(30),
  missing_ind    VARCHAR2(10),
  first_scraped  VARCHAR2(30),
  last_scraped   VARCHAR2(30),
  as_of          VARCHAR2(30),
  staged_at      DATE DEFAULT SYSDATE
);

PROMPT Staging objects created.
