/* =====================================================================
   Kliniki360 - 01_create_tables.sql
   Drops and recreates the Kliniki360 tables.

   26 tables in 7 groups:
     Reference ...... COUNTRY, ADMIN1_REGION, FACILITY_TYPE, OWNERSHIP_TYPE,
                      OWNERSHIP_ALIAS, COORDINATE_SOURCE, SERVICE
     Core ........... FACILITY, FACILITY_SERVICE
     Workflow ....... CHANGE_REQUEST, CITIZEN_REPORT
     Users .......... APP_ROLE, APP_USER, USER_SCOPE, USER_SESSION
     History/alerts . AUDIT_LOG, FACILITY_STATUS_HISTORY, ALERT
     Prediction ..... POPULATION_STAT, COVERAGE_FORECAST
     USSD ........... USSD_MENU, USSD_SESSION
     Settings/load .. APP_SETTING, LOAD_RUN, STG_FACILITY, REJECTED_ROW
   (The external tables are created in 03_external_table.sql and
    15_population_forecast.sql.)
   ===================================================================== */

SET DEFINE OFF

/* ---------- 0. Drop existing objects (children first) ---------- */
BEGIN
  FOR t IN (
    SELECT table_name FROM user_tables
    WHERE table_name IN (
      'REJECTED_ROW','STG_FACILITY','LOAD_RUN','APP_SETTING',
      'USSD_SESSION','USSD_MENU','COVERAGE_FORECAST','POPULATION_STAT',
      'ALERT','FACILITY_STATUS_HISTORY','AUDIT_LOG',
      'CITIZEN_REPORT','CHANGE_REQUEST','USER_SESSION','USER_SCOPE',
      'FACILITY_SERVICE','APP_USER','FACILITY','APP_ROLE','SERVICE',
      'COORDINATE_SOURCE','OWNERSHIP_ALIAS','OWNERSHIP_TYPE',
      'FACILITY_TYPE','ADMIN1_REGION','COUNTRY')
  ) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

/* =====================================================================
   1. REFERENCE TABLES
   ===================================================================== */

-- One row per country (50 in the source file).
CREATE TABLE country (
  country_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  country_name    VARCHAR2(60 CHAR)  NOT NULL,
  iso3_code       CHAR(3),
  created_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_country      PRIMARY KEY (country_id),
  CONSTRAINT uq_country_name UNIQUE (country_name),
  CONSTRAINT uq_country_iso3 UNIQUE (iso3_code),
  CONSTRAINT ck_country_iso3 CHECK (iso3_code IS NULL OR REGEXP_LIKE(iso3_code, '^[A-Z]{3}$'))
);

-- First-level region (province / state / region) of a country.
-- facility_count is kept up to date by a trigger (automatic total).
CREATE TABLE admin1_region (
  admin1_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  country_id      NUMBER        NOT NULL,
  admin1_name     VARCHAR2(60 CHAR)  NOT NULL,
  facility_count  NUMBER DEFAULT 0 NOT NULL,
  CONSTRAINT pk_admin1          PRIMARY KEY (admin1_id),
  CONSTRAINT fk_admin1_country  FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT uq_admin1_name     UNIQUE (country_id, admin1_name),
  CONSTRAINT ck_admin1_count    CHECK (facility_count >= 0)
);

-- Official facility types, defined per country.
-- level_group lets people search across countries (clinic vs hospital).
CREATE TABLE facility_type (
  type_id         NUMBER GENERATED ALWAYS AS IDENTITY,
  country_id      NUMBER        NOT NULL,
  type_name       VARCHAR2(50 CHAR)  NOT NULL,
  level_group     VARCHAR2(20 CHAR)  DEFAULT 'OTHER' NOT NULL,
  CONSTRAINT pk_facility_type     PRIMARY KEY (type_id),
  CONSTRAINT fk_ftype_country     FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT uq_ftype_name        UNIQUE (country_id, type_name),
  CONSTRAINT ck_ftype_level       CHECK (level_group IN ('HEALTH_POST','CLINIC','HEALTH_CENTRE','HOSPITAL','OTHER'))
);

-- Standard ownership categories (the file uses 20 different spellings).
CREATE TABLE ownership_type (
  ownership_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  ownership_code  VARCHAR2(20 CHAR)  NOT NULL,
  ownership_name  VARCHAR2(80 CHAR)  NOT NULL,
  CONSTRAINT pk_ownership       PRIMARY KEY (ownership_id),
  CONSTRAINT uq_ownership_code  UNIQUE (ownership_code)
);

-- Maps every raw ownership value found in the file to one standard category.
CREATE TABLE ownership_alias (
  raw_value       VARCHAR2(60 CHAR)  NOT NULL,
  ownership_id    NUMBER        NOT NULL,
  CONSTRAINT pk_ownership_alias PRIMARY KEY (raw_value),
  CONSTRAINT fk_oalias_owner    FOREIGN KEY (ownership_id) REFERENCES ownership_type (ownership_id)
);

-- Where a facility's coordinates came from (GPS, Google Earth, ...).
CREATE TABLE coordinate_source (
  coord_source_id NUMBER GENERATED ALWAYS AS IDENTITY,
  source_name     VARCHAR2(40 CHAR)  NOT NULL,
  accuracy_rank   NUMBER(1)     NOT NULL,
  CONSTRAINT pk_coord_source    PRIMARY KEY (coord_source_id),
  CONSTRAINT uq_coord_source    UNIQUE (source_name),
  CONSTRAINT ck_coord_rank      CHECK (accuracy_rank BETWEEN 1 AND 5)   -- 1 = most accurate
);

-- Services a facility can offer.
CREATE TABLE service (
  service_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  service_name    VARCHAR2(60 CHAR)  NOT NULL,
  CONSTRAINT pk_service         PRIMARY KEY (service_id),
  CONSTRAINT uq_service_name    UNIQUE (service_name)
);

/* =====================================================================
   2. USERS AND ROLES
   ===================================================================== */

-- Staff roles. Citizens never log in, so they have no role row.
CREATE TABLE app_role (
  role_id         NUMBER GENERATED ALWAYS AS IDENTITY,
  role_code       VARCHAR2(30 CHAR)  NOT NULL,
  role_name       VARCHAR2(60 CHAR)  NOT NULL,
  CONSTRAINT pk_app_role        PRIMARY KEY (role_id),
  CONSTRAINT uq_role_code       UNIQUE (role_code),
  CONSTRAINT ck_role_code       CHECK (role_code IN ('FACILITY_MANAGER','HEALTH_OFFICER','ADMIN'))
);

/* =====================================================================
   3. CORE: FACILITIES
   ===================================================================== */

CREATE TABLE facility (
  facility_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  admin1_id         NUMBER        NOT NULL,
  type_id           NUMBER        NOT NULL,
  ownership_id      NUMBER        NOT NULL,
  coord_source_id   NUMBER,
  facility_name     VARCHAR2(100 CHAR) NOT NULL,
  latitude          NUMBER(9,6),
  longitude         NUMBER(9,6),
  status            VARCHAR2(15 CHAR)  DEFAULT 'OPEN' NOT NULL,
  location_status   VARCHAR2(10 CHAR)  DEFAULT 'OK'   NOT NULL,
  data_source       VARCHAR2(30 CHAR)  DEFAULT 'KWTRP-2019' NOT NULL,
  source_row_no     NUMBER,                       -- row number in the original file
  created_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  created_by        NUMBER,
  updated_at        TIMESTAMP,
  updated_by        NUMBER,
  CONSTRAINT pk_facility          PRIMARY KEY (facility_id),
  CONSTRAINT fk_fac_admin1        FOREIGN KEY (admin1_id)       REFERENCES admin1_region (admin1_id),
  CONSTRAINT fk_fac_type          FOREIGN KEY (type_id)         REFERENCES facility_type (type_id),
  CONSTRAINT fk_fac_owner         FOREIGN KEY (ownership_id)    REFERENCES ownership_type (ownership_id),
  CONSTRAINT fk_fac_coordsrc      FOREIGN KEY (coord_source_id) REFERENCES coordinate_source (coord_source_id),
  CONSTRAINT ck_fac_status        CHECK (status IN ('OPEN','TEMP_CLOSED','UNDER_REVIEW','CLOSED')),
  CONSTRAINT ck_fac_locstatus     CHECK (location_status IN ('OK','MISSING','SUSPECT')),
  -- Business rule 1: coordinates inside sub-Saharan Africa
  CONSTRAINT ck_fac_lat           CHECK (latitude  IS NULL OR latitude  BETWEEN -35 AND 26),
  CONSTRAINT ck_fac_lon           CHECK (longitude IS NULL OR longitude BETWEEN -26 AND 64),
  -- both coordinates present, or both missing
  CONSTRAINT ck_fac_latlon_pair   CHECK ((latitude IS NULL AND longitude IS NULL)
                                       OR (latitude IS NOT NULL AND longitude IS NOT NULL)),
  -- a facility without coordinates must be flagged
  CONSTRAINT ck_fac_missing_flag  CHECK (latitude IS NOT NULL OR location_status = 'MISSING'),
  CONSTRAINT ck_fac_name_trim     CHECK (facility_name = TRIM(facility_name))
);
CREATE INDEX ix_fac_admin1   ON facility (admin1_id);
CREATE INDEX ix_fac_type     ON facility (type_id);
CREATE INDEX ix_fac_owner    ON facility (ownership_id);
CREATE INDEX ix_fac_name     ON facility (UPPER(facility_name));
CREATE INDEX ix_fac_latlon   ON facility (latitude, longitude);

-- Staff accounts (facility managers, health officers, administrators).
CREATE TABLE app_user (
  user_id           NUMBER GENERATED ALWAYS AS IDENTITY,
  username          VARCHAR2(40 CHAR)  NOT NULL,
  full_name         VARCHAR2(100 CHAR) NOT NULL,
  email             VARCHAR2(120 CHAR),
  phone_number      VARCHAR2(20 CHAR),
  password_hash     VARCHAR2(64 CHAR)  NOT NULL,     -- SHA-256 of salt + password, never the password
  password_salt     VARCHAR2(32 CHAR)  NOT NULL,
  role_id           NUMBER        NOT NULL,
  facility_id       NUMBER,                     -- managers only
  is_active         CHAR(1)       DEFAULT 'Y' NOT NULL,
  failed_logins     NUMBER(2)     DEFAULT 0   NOT NULL,
  locked_until      TIMESTAMP,
  created_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_app_user          PRIMARY KEY (user_id),
  CONSTRAINT uq_app_user_name     UNIQUE (username),
  CONSTRAINT uq_app_user_phone    UNIQUE (phone_number),
  CONSTRAINT fk_user_role         FOREIGN KEY (role_id)     REFERENCES app_role (role_id),
  CONSTRAINT fk_user_facility     FOREIGN KEY (facility_id) REFERENCES facility (facility_id),
  CONSTRAINT ck_user_active       CHECK (is_active IN ('Y','N')),
  CONSTRAINT ck_user_failed       CHECK (failed_logins >= 0),
  CONSTRAINT ck_user_email        CHECK (email IS NULL OR REGEXP_LIKE(email, '^[^@ ]+@[^@ ]+\.[^@ ]+$')),
  CONSTRAINT ck_user_username     CHECK (REGEXP_LIKE(username, '^[a-z0-9._]{3,40}$'))
);

-- Who created / last changed a facility (added after APP_USER exists).
ALTER TABLE facility ADD CONSTRAINT fk_fac_created_by FOREIGN KEY (created_by) REFERENCES app_user (user_id);
ALTER TABLE facility ADD CONSTRAINT fk_fac_updated_by FOREIGN KEY (updated_by) REFERENCES app_user (user_id);

-- The country or region an officer/manager may act on.
-- admin1_id empty = the whole country.
CREATE TABLE user_scope (
  scope_id          NUMBER GENERATED ALWAYS AS IDENTITY,
  user_id           NUMBER NOT NULL,
  country_id        NUMBER NOT NULL,
  admin1_id         NUMBER,
  CONSTRAINT pk_user_scope        PRIMARY KEY (scope_id),
  CONSTRAINT fk_scope_user        FOREIGN KEY (user_id)    REFERENCES app_user (user_id),
  CONSTRAINT fk_scope_country     FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT fk_scope_admin1      FOREIGN KEY (admin1_id)  REFERENCES admin1_region (admin1_id),
  CONSTRAINT uq_user_scope        UNIQUE (user_id, country_id, admin1_id)
);
CREATE INDEX ix_scope_user ON user_scope (user_id);

-- Website login sessions. login() returns the token, every PL/SQL action
-- receives it and checks role, active status and expiry.
CREATE TABLE user_session (
  session_token     VARCHAR2(64 CHAR)  NOT NULL,
  user_id           NUMBER        NOT NULL,
  created_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  expires_at        TIMESTAMP     NOT NULL,
  ended_at          TIMESTAMP,
  CONSTRAINT pk_user_session      PRIMARY KEY (session_token),
  CONSTRAINT fk_usess_user        FOREIGN KEY (user_id) REFERENCES app_user (user_id),
  CONSTRAINT ck_usess_expiry      CHECK (expires_at > created_at)
);
CREATE INDEX ix_usess_user ON user_session (user_id);

-- Services each facility offers (many-to-many link).
CREATE TABLE facility_service (
  facility_id       NUMBER NOT NULL,
  service_id        NUMBER NOT NULL,
  confirmed_on      DATE DEFAULT SYSDATE NOT NULL,      -- expires after N days (APP_SETTING)
  confirmed_by      NUMBER,
  CONSTRAINT pk_facility_service  PRIMARY KEY (facility_id, service_id),
  CONSTRAINT fk_fsvc_facility     FOREIGN KEY (facility_id)  REFERENCES facility (facility_id),
  CONSTRAINT fk_fsvc_service      FOREIGN KEY (service_id)   REFERENCES service (service_id),
  CONSTRAINT fk_fsvc_user         FOREIGN KEY (confirmed_by) REFERENCES app_user (user_id)
);
CREATE INDEX ix_fsvc_service ON facility_service (service_id);

/* =====================================================================
   4. WORKFLOW
   ===================================================================== */

-- A proposed new facility, change or closure, waiting for approval.
CREATE TABLE change_request (
  request_id          NUMBER GENERATED ALWAYS AS IDENTITY,
  request_type        VARCHAR2(20 CHAR)  NOT NULL,
  facility_id         NUMBER,                       -- empty for NEW_FACILITY
  new_facility_name   VARCHAR2(100 CHAR),
  new_admin1_id       NUMBER,
  new_type_id         NUMBER,
  new_ownership_id    NUMBER,
  new_latitude        NUMBER(9,6),
  new_longitude       NUMBER(9,6),
  new_coord_source_id NUMBER,
  reason              VARCHAR2(400 CHAR),
  status              VARCHAR2(10 CHAR)  DEFAULT 'PENDING' NOT NULL,
  requested_by        NUMBER        NOT NULL,
  requested_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  reviewed_by         NUMBER,
  reviewed_at         TIMESTAMP,
  review_comment      VARCHAR2(400 CHAR),
  CONSTRAINT pk_change_request    PRIMARY KEY (request_id),
  CONSTRAINT fk_creq_facility     FOREIGN KEY (facility_id)         REFERENCES facility (facility_id),
  CONSTRAINT fk_creq_admin1       FOREIGN KEY (new_admin1_id)       REFERENCES admin1_region (admin1_id),
  CONSTRAINT fk_creq_type         FOREIGN KEY (new_type_id)         REFERENCES facility_type (type_id),
  CONSTRAINT fk_creq_owner        FOREIGN KEY (new_ownership_id)    REFERENCES ownership_type (ownership_id),
  CONSTRAINT fk_creq_coordsrc     FOREIGN KEY (new_coord_source_id) REFERENCES coordinate_source (coord_source_id),
  CONSTRAINT fk_creq_requester    FOREIGN KEY (requested_by)        REFERENCES app_user (user_id),
  CONSTRAINT fk_creq_reviewer     FOREIGN KEY (reviewed_by)         REFERENCES app_user (user_id),
  CONSTRAINT ck_creq_type         CHECK (request_type IN ('NEW_FACILITY','UPDATE_FACILITY','CLOSE_FACILITY')),
  CONSTRAINT ck_creq_status       CHECK (status IN ('PENDING','APPROVED','REJECTED')),
  -- NEW_FACILITY has no facility yet, the others must point to one
  CONSTRAINT ck_creq_target       CHECK ((request_type = 'NEW_FACILITY' AND (facility_id IS NULL OR status = 'APPROVED'))
                                      OR (request_type <> 'NEW_FACILITY' AND facility_id IS NOT NULL)),
  -- a new facility needs at least name, region, type and owner
  CONSTRAINT ck_creq_new_fields   CHECK (request_type <> 'NEW_FACILITY'
                                      OR (new_facility_name IS NOT NULL AND new_admin1_id IS NOT NULL
                                          AND new_type_id IS NOT NULL AND new_ownership_id IS NOT NULL)),
  CONSTRAINT ck_creq_close_reason CHECK (request_type <> 'CLOSE_FACILITY' OR reason IS NOT NULL),
  -- Business rule 5: nobody approves their own request, rejection needs a reason
  CONSTRAINT ck_creq_not_self     CHECK (reviewed_by IS NULL OR reviewed_by <> requested_by),
  CONSTRAINT ck_creq_reject_note  CHECK (status <> 'REJECTED' OR review_comment IS NOT NULL),
  CONSTRAINT ck_creq_reviewed     CHECK (status = 'PENDING' OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)),
  CONSTRAINT ck_creq_lat          CHECK (new_latitude  IS NULL OR new_latitude  BETWEEN -35 AND 26),
  CONSTRAINT ck_creq_lon          CHECK (new_longitude IS NULL OR new_longitude BETWEEN -26 AND 64)
);
CREATE INDEX ix_creq_facility ON change_request (facility_id);
CREATE INDEX ix_creq_status   ON change_request (status);

-- A problem reported by a citizen (USSD, AI chat or website).
CREATE TABLE citizen_report (
  report_id           NUMBER GENERATED ALWAYS AS IDENTITY,
  facility_id         NUMBER        NOT NULL,
  report_type         VARCHAR2(20 CHAR)  NOT NULL,
  details             VARCHAR2(400 CHAR),
  channel             VARCHAR2(10 CHAR)  NOT NULL,
  reporter_phone_hash VARCHAR2(64 CHAR),                  -- hashed: used only to limit spam
  status              VARCHAR2(10 CHAR)  DEFAULT 'OPEN' NOT NULL,
  created_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  due_at              TIMESTAMP,                     -- filled by trigger (created + 14 days)
  resolved_by         NUMBER,
  resolved_at         TIMESTAMP,
  resolution_note     VARCHAR2(400 CHAR),
  CONSTRAINT pk_citizen_report    PRIMARY KEY (report_id),
  CONSTRAINT fk_crep_facility     FOREIGN KEY (facility_id) REFERENCES facility (facility_id),
  CONSTRAINT fk_crep_resolver     FOREIGN KEY (resolved_by) REFERENCES app_user (user_id),
  CONSTRAINT ck_crep_type         CHECK (report_type IN ('CLOSED','WRONG_LOCATION','SERVICE_MISSING','OTHER')),
  CONSTRAINT ck_crep_channel      CHECK (channel IN ('USSD','WEB','AI_CHAT')),
  CONSTRAINT ck_crep_status       CHECK (status IN ('OPEN','RESOLVED','ESCALATED')),
  CONSTRAINT ck_crep_resolved     CHECK (status <> 'RESOLVED'
                                      OR (resolved_by IS NOT NULL AND resolved_at IS NOT NULL AND resolution_note IS NOT NULL))
);
CREATE INDEX ix_crep_facility ON citizen_report (facility_id, status);

/* =====================================================================
   5. HISTORY AND ALERTS
   ===================================================================== */

-- Every important change and decision: who, what, when.
CREATE TABLE audit_log (
  audit_id          NUMBER GENERATED ALWAYS AS IDENTITY,
  table_name        VARCHAR2(30 CHAR)   NOT NULL,
  record_id         VARCHAR2(64 CHAR)   NOT NULL,
  action            VARCHAR2(20 CHAR)   NOT NULL,
  old_values        VARCHAR2(4000 CHAR),
  new_values        VARCHAR2(4000 CHAR),
  app_user_id       NUMBER,                    -- the logged-in Kliniki360 user (empty = system/public)
  db_user           VARCHAR2(128 CHAR) DEFAULT USER NOT NULL,
  action_at         TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit_log         PRIMARY KEY (audit_id),
  CONSTRAINT fk_audit_user        FOREIGN KEY (app_user_id) REFERENCES app_user (user_id),
  CONSTRAINT ck_audit_action      CHECK (action IN ('INSERT','UPDATE','DELETE','APPROVE','REJECT',
                                                    'LOGIN','LOGIN_FAILED','LOGOUT','RESOLVE','ESCALATE','LOAD'))
);
CREATE INDEX ix_audit_table ON audit_log (table_name, record_id);
CREATE INDEX ix_audit_time  ON audit_log (action_at);

-- Every status change of a facility (open / closed ...).
CREATE TABLE facility_status_history (
  history_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  facility_id       NUMBER        NOT NULL,
  old_status        VARCHAR2(15 CHAR),
  new_status        VARCHAR2(15 CHAR)  NOT NULL,
  changed_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  changed_by        NUMBER,
  reason            VARCHAR2(400 CHAR),
  CONSTRAINT pk_fac_status_hist   PRIMARY KEY (history_id),
  CONSTRAINT fk_fsh_facility      FOREIGN KEY (facility_id) REFERENCES facility (facility_id),
  CONSTRAINT fk_fsh_user          FOREIGN KEY (changed_by)  REFERENCES app_user (user_id)
);
CREATE INDEX ix_fsh_facility ON facility_status_history (facility_id);

-- Alerts created automatically by triggers and jobs.
CREATE TABLE alert (
  alert_id          NUMBER GENERATED ALWAYS AS IDENTITY,
  alert_type        VARCHAR2(30 CHAR)  NOT NULL,
  severity          VARCHAR2(10 CHAR)  DEFAULT 'MEDIUM' NOT NULL,
  facility_id       NUMBER,
  country_id        NUMBER,
  message           VARCHAR2(400 CHAR) NOT NULL,
  status            VARCHAR2(15 CHAR)  DEFAULT 'NEW' NOT NULL,
  created_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  acknowledged_by   NUMBER,
  acknowledged_at   TIMESTAMP,
  CONSTRAINT pk_alert             PRIMARY KEY (alert_id),
  CONSTRAINT fk_alert_facility    FOREIGN KEY (facility_id)     REFERENCES facility (facility_id),
  CONSTRAINT fk_alert_country     FOREIGN KEY (country_id)      REFERENCES country (country_id),
  CONSTRAINT fk_alert_user        FOREIGN KEY (acknowledged_by) REFERENCES app_user (user_id),
  CONSTRAINT ck_alert_type        CHECK (alert_type IN ('REPORT_THRESHOLD','REPORT_OVERDUE','SERVICE_EXPIRED',
                                                        'LOW_DENSITY_FORECAST','CHANGE_PENDING')),
  CONSTRAINT ck_alert_severity    CHECK (severity IN ('LOW','MEDIUM','HIGH')),
  CONSTRAINT ck_alert_status      CHECK (status IN ('NEW','ACKNOWLEDGED','CLOSED')),
  CONSTRAINT ck_alert_target      CHECK (facility_id IS NOT NULL OR country_id IS NOT NULL)
);
CREATE INDEX ix_alert_status ON alert (status, alert_type);

/* =====================================================================
   6. PREDICTION
   ===================================================================== */

-- Yearly population per country (World Bank, World Development Indicators).
CREATE TABLE population_stat (
  country_id        NUMBER      NOT NULL,
  stat_year         NUMBER(4)   NOT NULL,
  population        NUMBER(12)  NOT NULL,
  source            VARCHAR2(60 CHAR) DEFAULT 'World Bank WDI SP.POP.TOTL' NOT NULL,
  CONSTRAINT pk_population_stat   PRIMARY KEY (country_id, stat_year),
  CONSTRAINT fk_pop_country       FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT ck_pop_year          CHECK (stat_year BETWEEN 1960 AND 2100),
  CONSTRAINT ck_pop_value         CHECK (population > 0)
);

-- Forecast results from the two methods, one is marked as chosen.
CREATE TABLE coverage_forecast (
  forecast_id           NUMBER GENERATED ALWAYS AS IDENTITY,
  country_id            NUMBER       NOT NULL,
  target_year           NUMBER(4)    NOT NULL,
  method                VARCHAR2(10 CHAR) NOT NULL,
  predicted_population  NUMBER(12)   NOT NULL,
  facility_count        NUMBER       NOT NULL,
  facilities_per_10k    NUMBER(8,3)  NOT NULL,
  backtest_mape         NUMBER(6,3),                  -- average % error on hidden years
  is_chosen             CHAR(1) DEFAULT 'N' NOT NULL,
  created_at            TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_coverage_forecast PRIMARY KEY (forecast_id),
  CONSTRAINT fk_fcst_country      FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT uq_fcst              UNIQUE (country_id, target_year, method),
  CONSTRAINT ck_fcst_method       CHECK (method IN ('LINEAR','CAGR')),
  CONSTRAINT ck_fcst_chosen       CHECK (is_chosen IN ('Y','N')),
  CONSTRAINT ck_fcst_values       CHECK (predicted_population > 0 AND facility_count >= 0 AND facilities_per_10k >= 0)
);

/* =====================================================================
   7. USSD (citizens with basic phones)
   ===================================================================== */

-- The USSD menu tree. parent_menu_id empty = the main menu.
CREATE TABLE ussd_menu (
  menu_id           NUMBER GENERATED ALWAYS AS IDENTITY,
  parent_menu_id    NUMBER,
  option_no         NUMBER(1),
  label             VARCHAR2(40 CHAR)  NOT NULL,
  action_code       VARCHAR2(30 CHAR)  NOT NULL,
  prompt_text       VARCHAR2(160 CHAR),                 -- text shown when the option is chosen
  CONSTRAINT pk_ussd_menu         PRIMARY KEY (menu_id),
  CONSTRAINT fk_ussd_parent       FOREIGN KEY (parent_menu_id) REFERENCES ussd_menu (menu_id),
  CONSTRAINT uq_ussd_option       UNIQUE (parent_menu_id, option_no),
  CONSTRAINT ck_ussd_option       CHECK (option_no IS NULL OR option_no BETWEEN 0 AND 9),
  CONSTRAINT ck_ussd_action       CHECK (action_code IN ('MAIN_MENU','SUBMENU','FIND_NEAREST','FACILITY_SERVICES',
                                                       'REPORT_PROBLEM','PICK_LEVEL','ENTER_PLACE','PICK_FACILITY',
                                                       'PICK_REPORT_TYPE','EXIT'))
);

-- One USSD conversation. The phone number is stored only as a hash and a masked form.
CREATE TABLE ussd_session (
  session_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  phone_hash        VARCHAR2(64 CHAR)  NOT NULL,
  phone_masked      VARCHAR2(20 CHAR)  NOT NULL,       -- e.g. +250 78*** **11
  current_menu_id   NUMBER,
  state_data        VARCHAR2(500 CHAR),                -- choices so far, e.g. LEVEL=HOSPITAL,PLACE=Huye
  status            VARCHAR2(10 CHAR)  DEFAULT 'ACTIVE' NOT NULL,
  started_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  last_activity     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_ussd_session      PRIMARY KEY (session_id),
  CONSTRAINT fk_ussd_sess_menu    FOREIGN KEY (current_menu_id) REFERENCES ussd_menu (menu_id),
  CONSTRAINT ck_ussd_sess_status  CHECK (status IN ('ACTIVE','ENDED','TIMED_OUT'))
);
CREATE INDEX ix_ussd_sess_phone ON ussd_session (phone_hash, status);

/* =====================================================================
   8. SETTINGS AND DATA LOADING
   ===================================================================== */

-- Limits used by rules and triggers, kept as data instead of hard-coded numbers.
CREATE TABLE app_setting (
  setting_key       VARCHAR2(40 CHAR)  NOT NULL,
  setting_value     NUMBER        NOT NULL,
  description       VARCHAR2(200 CHAR) NOT NULL,
  CONSTRAINT pk_app_setting PRIMARY KEY (setting_key)
);

-- One row per data load, with the totals for the load report.
CREATE TABLE load_run (
  load_run_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  source_file       VARCHAR2(200 CHAR) NOT NULL,
  started_at        TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at       TIMESTAMP,
  rows_read         NUMBER DEFAULT 0 NOT NULL,
  rows_loaded       NUMBER DEFAULT 0 NOT NULL,
  rows_rejected     NUMBER DEFAULT 0 NOT NULL,
  rows_flagged      NUMBER DEFAULT 0 NOT NULL,     -- loaded but marked (missing / suspect location, unknown owner)
  status            VARCHAR2(10 CHAR) DEFAULT 'RUNNING' NOT NULL,
  run_by            NUMBER,
  CONSTRAINT pk_load_run          PRIMARY KEY (load_run_id),
  CONSTRAINT fk_load_user         FOREIGN KEY (run_by) REFERENCES app_user (user_id),
  CONSTRAINT ck_load_status       CHECK (status IN ('RUNNING','DONE','FAILED')),
  CONSTRAINT ck_load_totals       CHECK (rows_loaded + rows_rejected <= rows_read)
);

-- Raw rows copied from the external table, exactly as in the file (all text).
CREATE TABLE stg_facility (
  stg_id            NUMBER GENERATED ALWAYS AS IDENTITY,
  load_run_id       NUMBER        NOT NULL,
  source_row_no     NUMBER        NOT NULL,
  raw_country       VARCHAR2(200 CHAR),
  raw_admin1        VARCHAR2(200 CHAR),
  raw_facility_name VARCHAR2(400 CHAR),
  raw_facility_type VARCHAR2(200 CHAR),
  raw_ownership     VARCHAR2(200 CHAR),
  raw_lat           VARCHAR2(50 CHAR),
  raw_long          VARCHAR2(50 CHAR),
  raw_ll_source     VARCHAR2(200 CHAR),
  CONSTRAINT pk_stg_facility      PRIMARY KEY (stg_id),
  CONSTRAINT fk_stg_load          FOREIGN KEY (load_run_id) REFERENCES load_run (load_run_id)
);
CREATE INDEX ix_stg_load ON stg_facility (load_run_id);

-- Bad rows are never lost: the raw row is kept with the reason it was rejected.
CREATE TABLE rejected_row (
  rejected_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  load_run_id       NUMBER        NOT NULL,
  stg_id            NUMBER        NOT NULL,
  source_row_no     NUMBER        NOT NULL,
  reason_code       VARCHAR2(30 CHAR)  NOT NULL,
  reason_text       VARCHAR2(400 CHAR) NOT NULL,
  raw_row           VARCHAR2(1500 CHAR),               -- the original values, joined with |
  rejected_at       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_rejected_row      PRIMARY KEY (rejected_id),
  CONSTRAINT fk_rej_load          FOREIGN KEY (load_run_id) REFERENCES load_run (load_run_id),
  CONSTRAINT fk_rej_stg           FOREIGN KEY (stg_id)      REFERENCES stg_facility (stg_id),
  CONSTRAINT ck_rej_reason        CHECK (reason_code IN ('EXACT_DUPLICATE','DUPLICATE_SAME_PLACE','MISSING_REQUIRED',
                                                       'BAD_COORDINATE','COORD_OUT_OF_RANGE','UNKNOWN_OWNERSHIP',
                                                       'UNKNOWN_COORD_SOURCE','NAME_TOO_LONG','OTHER'))
);
CREATE INDEX ix_rej_load ON rejected_row (load_run_id, reason_code);

PROMPT Kliniki360: 26 tables created.
