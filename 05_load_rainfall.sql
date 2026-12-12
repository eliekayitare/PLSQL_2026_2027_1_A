-- 05_load_rainfall.sql
-- 1. Create Directory
CREATE OR REPLACE DIRECTORY rain_data_dir AS 'C:\Users\HP\rain_watch\data';

-- 2. External Table for Rainfall
DROP TABLE ext_rainfall_raw;
CREATE TABLE ext_rainfall_raw (
    district_id       NUMBER,
    district_name     VARCHAR2(50),
    reading_date_str  VARCHAR2(20),
    precipitation_sum VARCHAR2(20),
    rain_sum          VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY rain_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            district_id,
            district_name,
            reading_date_str,
            precipitation_sum,
            rain_sum
        )
    )
    LOCATION ('rainfall_raw.csv')
)
REJECT LIMIT UNLIMITED;

-- 3. External Table for Discharge
DROP TABLE ext_discharge_raw;
CREATE TABLE ext_discharge_raw (
    district_id       NUMBER,
    district_name     VARCHAR2(50),
    reading_date_str  VARCHAR2(20),
    river_discharge   VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY rain_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            district_id,
            district_name,
            reading_date_str,
            river_discharge
        )
    )
    LOCATION ('discharge_raw.csv')
)
REJECT LIMIT UNLIMITED;