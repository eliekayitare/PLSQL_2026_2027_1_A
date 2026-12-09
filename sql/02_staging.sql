-- =====================================================
-- Script 02: staging table (raw copy of the CSV file)
-- Run as BIKESHARE, after script 02a was run as SYSTEM.
-- =====================================================

-- An EXTERNAL TABLE lets Oracle read a CSV file as if it were a table.
-- Every column is text (VARCHAR2) on purpose: this is the RAW data,
-- with all its mistakes. We clean it later in PL/SQL.
-- The columns are in the same order as the CSV file.

CREATE TABLE stg_trips (
    trip_id              VARCHAR2(100),
    duration             VARCHAR2(100),
    start_time           VARCHAR2(100),
    end_time             VARCHAR2(100),
    start_station        VARCHAR2(100),
    start_lat            VARCHAR2(100),
    start_lon            VARCHAR2(100),
    end_station          VARCHAR2(100),
    end_lat              VARCHAR2(100),
    end_lon              VARCHAR2(100),
    bike_id              VARCHAR2(100),
    plan_duration        VARCHAR2(100),
    trip_route_category  VARCHAR2(100),
    passholder_type      VARCHAR2(100),
    bike_type            VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY bike_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        NOBADFILE NOLOGFILE NODISCARDFILE
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('metro-trips-2026-q3.csv')
)
REJECT LIMIT UNLIMITED;

-- CHECK 1: how many rows did Oracle read? (expected: about 103106)
SELECT COUNT(*) AS total_rows FROM stg_trips;

-- CHECK 2: look at the first rows. Look closely at how start_time is written
-- (for example 2026-07-01 00:04:00 or 7/1/2026 0:04), the next script needs it.
SELECT * FROM stg_trips FETCH FIRST 5 ROWS ONLY;
