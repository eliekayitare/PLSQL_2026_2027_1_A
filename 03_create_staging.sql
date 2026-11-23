-- 03_create_staging.sql
-- Staging table: an EXTERNAL table that reads the 4 Comtrade CSV files directly from
-- COMTRADE_DIR. Nothing is copied yet; Oracle reads the files each time you query it.
-- All 47 columns are kept as text, exactly as in the CSV, so no row is lost at this stage.
-- Checking and converting the values happens later in PL/SQL.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
-- Column names are the CSV names in snake_case (refYear -> ref_year, cmdDesc -> cmd_desc, ...);
-- the CSV column "period" is called period_label because PERIOD is an Oracle keyword.
--
-- What the access parameters mean (Oracle does not allow comments inside them):
--   RECORDS DELIMITED BY X'0D0A'  each line ends with Windows CR+LF
--   CHARACTERSET AL32UTF8         the files are UTF-8 (units such as m2 with a superscript, names with accents)
--   FIELD NAMES ALL FILES IGNORE  skip the header line at the top of every file
--   BADFILE / LOGFILE             lines Oracle cannot read at all, and a log, are written to the same folder
--   OPTIONALLY ENCLOSED BY '"'    product names containing commas are wrapped in quotes
--   MISSING FIELD VALUES ARE NULL empty values become NULL

CREATE TABLE stg_comtrade_ext (
  type_code                   VARCHAR2(10),
  freq_code                   VARCHAR2(10),
  ref_period_id               VARCHAR2(20),
  ref_year                    VARCHAR2(10),
  ref_month                   VARCHAR2(10),
  period_label                VARCHAR2(10),
  reporter_code               VARCHAR2(10),
  reporter_iso                VARCHAR2(10),
  reporter_desc               VARCHAR2(100),
  flow_code                   VARCHAR2(10),
  flow_desc                   VARCHAR2(50),
  partner_code                VARCHAR2(10),
  partner_iso                 VARCHAR2(10),
  partner_desc                VARCHAR2(200),
  partner2_code               VARCHAR2(10),
  partner2_iso                VARCHAR2(10),
  partner2_desc               VARCHAR2(100),
  classification_code         VARCHAR2(10),
  classification_search_code  VARCHAR2(10),
  is_original_classification  VARCHAR2(10),
  cmd_code                    VARCHAR2(20),
  cmd_desc                    VARCHAR2(1000),
  aggr_level                  VARCHAR2(10),
  is_leaf                     VARCHAR2(10),
  customs_code                VARCHAR2(10),
  customs_desc                VARCHAR2(50),
  mos_code                    VARCHAR2(10),
  mot_code                    VARCHAR2(10),
  mot_desc                    VARCHAR2(50),
  qty_unit_code               VARCHAR2(10),
  qty_unit_abbr               VARCHAR2(50),
  qty                         VARCHAR2(50),
  is_qty_estimated            VARCHAR2(10),
  alt_qty_unit_code           VARCHAR2(10),
  alt_qty_unit_abbr           VARCHAR2(50),
  alt_qty                     VARCHAR2(50),
  is_alt_qty_estimated        VARCHAR2(10),
  net_wgt                     VARCHAR2(50),
  is_net_wgt_estimated        VARCHAR2(10),
  gross_wgt                   VARCHAR2(50),
  is_gross_wgt_estimated      VARCHAR2(10),
  cif_value                   VARCHAR2(50),
  fob_value                   VARCHAR2(50),
  primary_value               VARCHAR2(50),
  legacy_estimation_flag      VARCHAR2(10),
  is_reported                 VARCHAR2(10),
  is_aggregate                VARCHAR2(10)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY comtrade_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY X'0D0A'
    CHARACTERSET AL32UTF8
    FIELD NAMES ALL FILES IGNORE
    BADFILE comtrade_dir:'stg_comtrade.bad'
    LOGFILE comtrade_dir:'stg_comtrade.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      type_code                   CHAR(10),
      freq_code                   CHAR(10),
      ref_period_id               CHAR(20),
      ref_year                    CHAR(10),
      ref_month                   CHAR(10),
      period_label                CHAR(10),
      reporter_code               CHAR(10),
      reporter_iso                CHAR(10),
      reporter_desc               CHAR(100),
      flow_code                   CHAR(10),
      flow_desc                   CHAR(50),
      partner_code                CHAR(10),
      partner_iso                 CHAR(10),
      partner_desc                CHAR(200),
      partner2_code               CHAR(10),
      partner2_iso                CHAR(10),
      partner2_desc               CHAR(100),
      classification_code         CHAR(10),
      classification_search_code  CHAR(10),
      is_original_classification  CHAR(10),
      cmd_code                    CHAR(20),
      cmd_desc                    CHAR(1000),
      aggr_level                  CHAR(10),
      is_leaf                     CHAR(10),
      customs_code                CHAR(10),
      customs_desc                CHAR(50),
      mos_code                    CHAR(10),
      mot_code                    CHAR(10),
      mot_desc                    CHAR(50),
      qty_unit_code               CHAR(10),
      qty_unit_abbr               CHAR(50),
      qty                         CHAR(50),
      is_qty_estimated            CHAR(10),
      alt_qty_unit_code           CHAR(10),
      alt_qty_unit_abbr           CHAR(50),
      alt_qty                     CHAR(50),
      is_alt_qty_estimated        CHAR(10),
      net_wgt                     CHAR(50),
      is_net_wgt_estimated        CHAR(10),
      gross_wgt                   CHAR(50),
      is_gross_wgt_estimated      CHAR(10),
      cif_value                   CHAR(50),
      fob_value                   CHAR(50),
      primary_value               CHAR(50),
      legacy_estimation_flag      CHAR(10),
      is_reported                 CHAR(10),
      is_aggregate                CHAR(10)
    )
  )
  LOCATION ('comtrade_2014_2016.csv',
            'comtrade_2017_2019.csv',
            'comtrade_2020_2022.csv',
            'comtrade_2023_2025.csv')
)
REJECT LIMIT UNLIMITED;
