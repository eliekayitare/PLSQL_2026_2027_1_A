-- 03_staging_state_external_table.sql (run as ECOTRAIL)
-- Source: https://catalog.data.gov/dataset/nps-visitor-use-statistics-data-package-2025
-- File: Main_State_Data.csv | Total rows: 743,040 (15 statistics x 49,536)
-- 400 parks, 55 states, years 2016-2025, 26 parks appear in more than one state
-- Used only as a park-to-state lookup, never for visit counts (multi-state parks would be counted twice)

CREATE TABLE stg_nps_state_raw (
  unit_code   VARCHAR2(20),
  year_txt    VARCHAR2(20),
  month_txt   VARCHAR2(20),
  statistic   VARCHAR2(20),
  value_txt   VARCHAR2(100),
  state_id    VARCHAR2(10)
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
  LOCATION ('Main_State_Data.csv')
)
REJECT LIMIT UNLIMITED;

-- Checks
SELECT COUNT(*) FROM stg_nps_state_raw;
SELECT COUNT(DISTINCT unit_code) AS parks, COUNT(DISTINCT state_id) AS states,
       MIN(TO_NUMBER(year_txt)) AS first_year, MAX(TO_NUMBER(year_txt)) AS last_year
FROM stg_nps_state_raw WHERE statistic = 'TRV';
SELECT unit_code, COUNT(DISTINCT state_id) AS n_states
FROM stg_nps_state_raw GROUP BY unit_code
HAVING COUNT(DISTINCT state_id) > 1 ORDER BY n_states DESC;