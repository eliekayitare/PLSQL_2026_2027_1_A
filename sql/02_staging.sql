/* =====================================================================
   02_staging.sql           RUN AS: remit_app
   Staging layer.
   1. stg_rpw_ext : EXTERNAL TABLE that reads the 4 raw text files in
                    C:\rpw_data directly (nothing is copied yet).
   2. stg_rpw_raw : normal table, a raw copy of the file with a row
                    number. Every column is text, so NO row can fail
                    here - bad values are only judged later by etl_pkg.
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('STG_RPW_EXT','STG_RPW_RAW')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE stg_rpw_ext (
  src_id              VARCHAR2(30),
  period              VARCHAR2(30),
  source_code         VARCHAR2(10),
  source_name         VARCHAR2(100),
  source_region       VARCHAR2(100),
  source_income       VARCHAR2(60),
  source_lending      VARCHAR2(30),
  source_g8g20        VARCHAR2(30),
  destination_code    VARCHAR2(10),
  destination_name    VARCHAR2(100),
  destination_region  VARCHAR2(100),
  destination_income  VARCHAR2(60),
  destination_lending VARCHAR2(30),
  destination_g8g20   VARCHAR2(30),
  firm                VARCHAR2(200),
  firm_type           VARCHAR2(100),
  payment_instrument  VARCHAR2(200),
  access_point        VARCHAR2(200),
  speed_actual        VARCHAR2(50),
  cc1_lcu_amount      VARCHAR2(40),
  cc1_denom_amount    VARCHAR2(40),
  cc1_lcu_code        VARCHAR2(10),
  cc1_lcu_fee         VARCHAR2(40),
  cc1_lcu_fx_rate     VARCHAR2(40),
  cc1_fx_margin       VARCHAR2(40),
  cc1_total_cost      VARCHAR2(40),
  cc2_lcu_amount      VARCHAR2(40),
  cc2_denom_amount    VARCHAR2(40),
  cc2_lcu_code        VARCHAR2(10),
  cc2_lcu_fee         VARCHAR2(40),
  cc2_lcu_fx_rate     VARCHAR2(40),
  cc2_fx_margin       VARCHAR2(40),
  cc2_total_cost      VARCHAR2(40),
  inter_lcu_bank_fx   VARCHAR2(40),
  transparent         VARCHAR2(20),
  standard_note       VARCHAR2(1000),
  note2               VARCHAR2(1000),
  network_coverage    VARCHAR2(30),
  pickup_location     VARCHAR2(100),
  pickup_method       VARCHAR2(100),
  date_collected      VARCHAR2(30),
  corridor            VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY rpw_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    CHARACTERSET AL32UTF8
    BADFILE rpw_dir:'rpw_ext.bad'
    LOGFILE rpw_dir:'rpw_ext.log'
    FIELDS TERMINATED BY '|'
    NOTRIM                          -- keep spaces: cleaning is done in PL/SQL
    MISSING FIELD VALUES ARE NULL
    (
      src_id CHAR(30), period CHAR(30), source_code CHAR(10), source_name CHAR(100),
      source_region CHAR(100), source_income CHAR(60), source_lending CHAR(30),
      source_g8g20 CHAR(30), destination_code CHAR(10), destination_name CHAR(100),
      destination_region CHAR(100), destination_income CHAR(60),
      destination_lending CHAR(30), destination_g8g20 CHAR(30), firm CHAR(200),
      firm_type CHAR(100), payment_instrument CHAR(200), access_point CHAR(200),
      speed_actual CHAR(50), cc1_lcu_amount CHAR(40), cc1_denom_amount CHAR(40),
      cc1_lcu_code CHAR(10), cc1_lcu_fee CHAR(40), cc1_lcu_fx_rate CHAR(40),
      cc1_fx_margin CHAR(40), cc1_total_cost CHAR(40), cc2_lcu_amount CHAR(40),
      cc2_denom_amount CHAR(40), cc2_lcu_code CHAR(10), cc2_lcu_fee CHAR(40),
      cc2_lcu_fx_rate CHAR(40), cc2_fx_margin CHAR(40), cc2_total_cost CHAR(40),
      inter_lcu_bank_fx CHAR(40), transparent CHAR(20), standard_note CHAR(1000),
      note2 CHAR(1000), network_coverage CHAR(30), pickup_location CHAR(100),
      pickup_method CHAR(100), date_collected CHAR(30), corridor CHAR(20)
    )
  )
  LOCATION ('rpw_raw_part00.csv','rpw_raw_part01.csv','rpw_raw_part02.csv','rpw_raw_part03.csv')
)
REJECT LIMIT UNLIMITED;

-- Raw copy inside the database (same columns + row number + load id)
CREATE TABLE stg_rpw_raw AS
  SELECT CAST(NULL AS NUMBER) AS stg_row_id, e.*
    FROM stg_rpw_ext e
   WHERE 1 = 0;
ALTER TABLE stg_rpw_raw ADD CONSTRAINT pk_stg_rpw_raw PRIMARY KEY (stg_row_id);

-- Quick check: this should show 204469
SELECT COUNT(*) AS rows_in_files FROM stg_rpw_ext;

PROMPT 02_staging.sql finished.
