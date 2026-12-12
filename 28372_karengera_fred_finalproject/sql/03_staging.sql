-- 03_staging.sql
-- staging tables. everything is varchar here so no row is lost even if
-- a value is wrong. stg_buildings_ext reads the csv directly (external table),
-- stg_buildings is a normal copy with an id per row.
-- the csv comes from data_prep/prepare_csv.py

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_BUILDINGS_EXT','STG_BUILDINGS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE stg_buildings_ext (
  uid_raw       VARCHAR2(50),
  model_raw     VARCHAR2(50),
  change_raw    VARCHAR2(50),
  ty2015_raw    VARCHAR2(50),
  ty2009_raw    VARCHAR2(50),
  name2015_raw  VARCHAR2(50),
  name2009_raw  VARCHAR2(50),
  height_raw    VARCHAR2(50),
  perim_raw     VARCHAR2(50),
  area_raw      VARCHAR2(50),
  lon_raw       VARCHAR2(50),
  lat_raw       VARCHAR2(50),
  sector_raw    VARCHAR2(100),
  district_raw  VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY kb_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE kb_data_dir:'kigali_buildings.bad'
    LOGFILE kb_data_dir:'kigali_buildings.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    ( uid_raw      CHAR(50),
      model_raw    CHAR(50),
      change_raw   CHAR(50),
      ty2015_raw   CHAR(50),
      ty2009_raw   CHAR(50),
      name2015_raw CHAR(50),
      name2009_raw CHAR(50),
      height_raw   CHAR(50),
      perim_raw    CHAR(50),
      area_raw     CHAR(50),
      lon_raw      CHAR(50),
      lat_raw      CHAR(50),
      sector_raw   CHAR(100),
      district_raw CHAR(100) )
  )
  LOCATION ('kigali_buildings.csv')
)
REJECT LIMIT UNLIMITED;

-- normal staging table
CREATE TABLE stg_buildings (
  stg_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_buildings PRIMARY KEY,
  uid_raw       VARCHAR2(50),
  model_raw     VARCHAR2(50),
  change_raw    VARCHAR2(50),
  ty2015_raw    VARCHAR2(50),
  ty2009_raw    VARCHAR2(50),
  name2015_raw  VARCHAR2(50),
  name2009_raw  VARCHAR2(50),
  height_raw    VARCHAR2(50),
  perim_raw     VARCHAR2(50),
  area_raw      VARCHAR2(50),
  lon_raw       VARCHAR2(50),
  lat_raw       VARCHAR2(50),
  sector_raw    VARCHAR2(100),
  district_raw  VARCHAR2(100),
  loaded_at     DATE DEFAULT SYSDATE
);

-- test: SELECT COUNT(*) FROM stg_buildings_ext;
