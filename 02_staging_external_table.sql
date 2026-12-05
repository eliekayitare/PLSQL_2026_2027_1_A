-- 02_staging_external_table.sql
-- Source: https://catalog.data.gov/dataset/nps-visitor-use-statistics-data-package-2025
-- File: Main_Data.csv | Total rows: 2,905,440 | 15 statistic codes x 193,696 rows each
-- TRV = Recreation Visits (source: NPS_VUStats_Data_2025_metadata.xml)

-- ===== Run as SYSTEM =====
ALTER SESSION SET CONTAINER = XEPDB1;
CREATE OR REPLACE DIRECTORY ecotrail_dir AS 'C:\oracle_data';
GRANT READ, WRITE ON DIRECTORY ecotrail_dir TO ecotrail;

-- ===== Run as ECOTRAIL =====
CREATE TABLE stg_nps_raw (
  unit_code   VARCHAR2(20),
  year_txt    VARCHAR2(20),
  month_txt   VARCHAR2(20),
  statistic   VARCHAR2(20),
  value_txt   VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY ecotrail_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('Main_Data.csv')
)
REJECT LIMIT UNLIMITED;

-- Checks
SELECT * FROM stg_nps_raw FETCH FIRST 10 ROWS ONLY;
SELECT COUNT(*) FROM stg_nps_raw;
SELECT statistic, COUNT(*) AS row_count FROM stg_nps_raw GROUP BY statistic ORDER BY row_count DESC;