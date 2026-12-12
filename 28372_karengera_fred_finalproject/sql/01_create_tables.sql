-- 01_create_tables.sql  (run as kigali)
-- all the tables. 16 in total:
-- lookups: roles, districts, sectors, building_types, change_types, survey_periods
-- main: app_users, buildings, building_observations, inspections
-- filled by triggers: sector_stats, alerts, predictions
-- history: audit_log, loading: load_runs, rejected_rows

-- drop tables first so i can rerun the script
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('REJECTED_ROWS','LOAD_RUNS','AUDIT_LOG',
              'PREDICTIONS','ALERTS','SECTOR_STATS','INSPECTIONS',
              'BUILDING_OBSERVATIONS','BUILDINGS','APP_USERS',
              'SURVEY_PERIODS','CHANGE_TYPES','BUILDING_TYPES',
              'SECTORS','DISTRICTS','ROLES')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- roles
CREATE TABLE roles (
  role_id      NUMBER(2)     CONSTRAINT pk_roles PRIMARY KEY,
  role_name    VARCHAR2(20)  NOT NULL CONSTRAINT uq_roles_name UNIQUE,
  description  VARCHAR2(200),
  CONSTRAINT ck_roles_name CHECK (role_name IN ('ADMIN','PLANNER','INSPECTOR'))
);

-- districts
CREATE TABLE districts (
  district_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_districts PRIMARY KEY,
  district_name  VARCHAR2(60) NOT NULL CONSTRAINT uq_districts_name UNIQUE
);

-- sectors (belong to a district)
CREATE TABLE sectors (
  sector_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_sectors PRIMARY KEY,
  sector_name  VARCHAR2(60) NOT NULL,
  district_id  NUMBER NOT NULL CONSTRAINT fk_sectors_district REFERENCES districts(district_id),
  CONSTRAINT uq_sectors UNIQUE (sector_name, district_id)
);

-- the 9 building types from the dataset
CREATE TABLE building_types (
  type_code     NUMBER(1)     CONSTRAINT pk_building_types PRIMARY KEY,
  type_name     VARCHAR2(20)  NOT NULL CONSTRAINT uq_building_types_name UNIQUE,
  description   VARCHAR2(200),
  min_area_m2   NUMBER(10,2),
  max_area_m2   NUMBER(10,2),
  min_height_m  NUMBER(6,2),
  max_height_m  NUMBER(6,2),
  CONSTRAINT ck_bt_code CHECK (type_code BETWEEN 1 AND 9)
);

-- change between 2009 and 2015
CREATE TABLE change_types (
  change_code  NUMBER(1)     CONSTRAINT pk_change_types PRIMARY KEY,
  description  VARCHAR2(200) NOT NULL,
  CONSTRAINT ck_ct_code CHECK (change_code BETWEEN 1 AND 6)
);

-- the two surveys
CREATE TABLE survey_periods (
  period_id     NUMBER(2)    CONSTRAINT pk_survey_periods PRIMARY KEY,
  period_label  VARCHAR2(20) NOT NULL CONSTRAINT uq_periods_label UNIQUE,
  ref_year      NUMBER(4)    NOT NULL CONSTRAINT uq_periods_year UNIQUE
);

-- users of the system
CREATE TABLE app_users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
  username    VARCHAR2(30)  NOT NULL CONSTRAINT uq_app_users_username UNIQUE,
  full_name   VARCHAR2(100) NOT NULL,
  role_id     NUMBER(2)     NOT NULL CONSTRAINT fk_users_role REFERENCES roles(role_id),
  sector_id   NUMBER        CONSTRAINT fk_users_sector REFERENCES sectors(sector_id),
  is_active   CHAR(1)       DEFAULT 'Y' NOT NULL,
  created_at  DATE          DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ck_users_active CHECK (is_active IN ('Y','N')),
  -- inspector needs a sector
  CONSTRAINT ck_users_inspector_sector CHECK (role_id <> 3 OR sector_id IS NOT NULL)
);

-- buildings, building_id = UID from the file
CREATE TABLE buildings (
  building_id     NUMBER        CONSTRAINT pk_buildings PRIMARY KEY,
  sector_id       NUMBER        NOT NULL CONSTRAINT fk_buildings_sector REFERENCES sectors(sector_id),
  change_code     NUMBER(1)     NOT NULL CONSTRAINT fk_buildings_change REFERENCES change_types(change_code),
  area_m2         NUMBER(12,2)  NOT NULL,
  perimeter_m     NUMBER(12,2),
  lon             NUMBER(10,6),
  lat             NUMBER(10,6),
  split_model     CHAR(1)       DEFAULT 'N' NOT NULL,
  status          VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
  last_inspected  DATE,
  created_at      DATE          DEFAULT SYSDATE NOT NULL,
  updated_at      DATE,
  updated_by      VARCHAR2(30),
  CONSTRAINT ck_buildings_area   CHECK (area_m2 >= 5),
  CONSTRAINT ck_buildings_perim  CHECK (perimeter_m IS NULL OR perimeter_m > 0),
  CONSTRAINT ck_buildings_split  CHECK (split_model IN ('Y','N')),
  CONSTRAINT ck_buildings_status CHECK (status IN ('ACTIVE','DEMOLISHED','UNDER_CONSTRUCTION'))
);

-- type + height of a building for each survey
CREATE TABLE building_observations (
  obs_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_observations PRIMARY KEY,
  building_id  NUMBER     NOT NULL CONSTRAINT fk_obs_building REFERENCES buildings(building_id) ON DELETE CASCADE,
  period_id    NUMBER(2)  NOT NULL CONSTRAINT fk_obs_period   REFERENCES survey_periods(period_id),
  type_code    NUMBER(1)  NOT NULL CONSTRAINT fk_obs_type     REFERENCES building_types(type_code),
  height_m     NUMBER(6,2),
  est_floors   NUMBER(3),
  source       VARCHAR2(10) DEFAULT 'SURVEY' NOT NULL,
  CONSTRAINT uq_obs_building_period UNIQUE (building_id, period_id),
  CONSTRAINT ck_obs_height CHECK (height_m IS NULL OR (height_m > 0 AND height_m <= 120)),
  CONSTRAINT ck_obs_source CHECK (source IN ('SURVEY','INSPECTION'))
);
CREATE INDEX ix_obs_period_type ON building_observations(period_id, type_code);
CREATE INDEX ix_buildings_sector ON buildings(sector_id);

-- inspections done by inspectors
CREATE TABLE inspections (
  inspection_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_inspections PRIMARY KEY,
  building_id      NUMBER       NOT NULL CONSTRAINT fk_insp_building  REFERENCES buildings(building_id) ON DELETE CASCADE,
  inspector_id     NUMBER       NOT NULL CONSTRAINT fk_insp_inspector REFERENCES app_users(user_id),
  inspection_date  DATE         DEFAULT SYSDATE NOT NULL,
  result           VARCHAR2(20) NOT NULL,
  notes            VARCHAR2(400),
  CONSTRAINT ck_insp_result CHECK (result IN ('CONFIRMED','DEMOLISHED','UNDER_CONSTRUCTION'))
);

-- totals per sector, updated by trigger
CREATE TABLE sector_stats (
  sector_id       NUMBER     NOT NULL CONSTRAINT fk_stats_sector REFERENCES sectors(sector_id),
  period_id       NUMBER(2)  NOT NULL CONSTRAINT fk_stats_period REFERENCES survey_periods(period_id),
  building_count  NUMBER     DEFAULT 0 NOT NULL,
  total_area_m2   NUMBER     DEFAULT 0 NOT NULL,
  multistorey_count NUMBER   DEFAULT 0 NOT NULL,
  last_updated    DATE       DEFAULT SYSDATE,
  CONSTRAINT pk_sector_stats PRIMARY KEY (sector_id, period_id),
  CONSTRAINT ck_stats_counts CHECK (building_count >= 0 AND total_area_m2 >= 0 AND multistorey_count >= 0)
);

-- alerts (made by triggers)
CREATE TABLE alerts (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_alerts PRIMARY KEY,
  alert_type   VARCHAR2(30)  NOT NULL,
  sector_id    NUMBER        CONSTRAINT fk_alerts_sector REFERENCES sectors(sector_id),
  building_id  NUMBER,
  message      VARCHAR2(400) NOT NULL,
  created_at   DATE          DEFAULT SYSDATE NOT NULL,
  is_read      CHAR(1)       DEFAULT 'N' NOT NULL,
  CONSTRAINT ck_alerts_type CHECK (alert_type IN ('HIGH_RISE','DEMOLITION','GROWTH_WARNING','DATA_LOAD')),
  CONSTRAINT ck_alerts_read CHECK (is_read IN ('Y','N'))
);

-- forecasts
CREATE TABLE predictions (
  pred_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
  sector_id        NUMBER      NOT NULL CONSTRAINT fk_pred_sector REFERENCES sectors(sector_id),
  target_year      NUMBER(4)   NOT NULL,
  method           VARCHAR2(20) NOT NULL,
  base_count_2015  NUMBER      NOT NULL,
  predicted_count  NUMBER      NOT NULL,
  created_at       DATE        DEFAULT SYSDATE NOT NULL,
  created_by       VARCHAR2(30),
  CONSTRAINT uq_pred UNIQUE (sector_id, target_year, method),
  CONSTRAINT ck_pred_method CHECK (method IN ('LINEAR','COMPOUND')),
  CONSTRAINT ck_pred_year   CHECK (target_year > 2015),
  CONSTRAINT ck_pred_count  CHECK (predicted_count >= 0)
);

-- history
CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
  table_name  VARCHAR2(30)   NOT NULL,
  record_id   VARCHAR2(50),
  action      VARCHAR2(20)   NOT NULL,
  old_value   VARCHAR2(4000),
  new_value   VARCHAR2(4000),
  changed_by  VARCHAR2(30)   NOT NULL,
  changed_at  TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);

-- one row each time i load the data
CREATE TABLE load_runs (
  run_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_runs PRIMARY KEY,
  started_at     DATE    DEFAULT SYSDATE NOT NULL,
  finished_at    DATE,
  rows_read      NUMBER  DEFAULT 0,
  rows_loaded    NUMBER  DEFAULT 0,
  rows_rejected  NUMBER  DEFAULT 0,
  rows_fixed     NUMBER  DEFAULT 0,
  run_by         VARCHAR2(30) NOT NULL
);

-- bad rows + why they were rejected
CREATE TABLE rejected_rows (
  reject_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected_rows PRIMARY KEY,
  run_id       NUMBER        NOT NULL CONSTRAINT fk_rej_run REFERENCES load_runs(run_id),
  stg_id       NUMBER,
  uid_raw      VARCHAR2(50),
  raw_line     VARCHAR2(1000),
  reason       VARCHAR2(200) NOT NULL,
  rejected_at  DATE          DEFAULT SYSDATE NOT NULL
);
CREATE INDEX ix_rej_run_reason ON rejected_rows(run_id, reason);
