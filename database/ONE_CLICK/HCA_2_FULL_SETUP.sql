-- =====================================================================
-- HumanCare Africa - HCA_2_FULL_SETUP.sql  (ONE FILE, no includes)
-- HOW TO RUN in SQL Developer: connect as HCA_OWNER (service FREEPDB1) -> open this file -> press F5 (Run Script).
-- Builds: 27 tables, indexes, reference data, 8 packages, procedures, functions, 16 triggers, views, demo users, grants.
-- To re-run: first run HCA_1_RESET_run_as_HCA_OWNER.sql. At the end it prints compile errors (must be none).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE


PROMPT ===== [1/23] tables/01_create_tables.sql =====
-- =====================================================================
-- HumanCare Africa  |  01_create_tables.sql
-- Oracle 19c / 21c / 23ai.  One column per line (parsed by documentation/generate_docs.py)
-- =====================================================================

-- ---------- Reference / security ----------
CREATE TABLE roles (
  role_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_roles PRIMARY KEY,
  role_code      VARCHAR2(30)  NOT NULL CONSTRAINT uq_roles_code UNIQUE,
  role_name      VARCHAR2(80)  NOT NULL,
  description    VARCHAR2(300)
);

CREATE TABLE permissions (
  permission_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_permissions PRIMARY KEY,
  permission_code VARCHAR2(40) NOT NULL CONSTRAINT uq_permissions_code UNIQUE,
  description     VARCHAR2(300)
);

CREATE TABLE role_permissions (
  role_id        NUMBER NOT NULL CONSTRAINT fk_rp_role REFERENCES roles(role_id),
  permission_id  NUMBER NOT NULL CONSTRAINT fk_rp_perm REFERENCES permissions(permission_id),
  CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE countries (
  country_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_countries PRIMARY KEY,
  iso3_code      VARCHAR2(3)   NOT NULL CONSTRAINT uq_countries_iso3 UNIQUE,
  country_name   VARCHAR2(120) NOT NULL,
  is_great_lakes CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_country_gl CHECK (is_great_lakes IN ('Y','N')),
  CONSTRAINT ck_country_iso3 CHECK (REGEXP_LIKE(iso3_code,'^[A-Z]{3}$'))
);

CREATE TABLE regions (
  region_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_regions PRIMARY KEY,
  country_id     NUMBER NOT NULL CONSTRAINT fk_regions_country REFERENCES countries(country_id),
  region_name    VARCHAR2(120) NOT NULL,
  CONSTRAINT uq_regions_name UNIQUE (country_id, region_name)
);

CREATE TABLE organisations (
  org_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_organisations PRIMARY KEY,
  org_name       VARCHAR2(160) NOT NULL CONSTRAINT uq_org_name UNIQUE,
  org_type       VARCHAR2(30)  NOT NULL CONSTRAINT ck_org_type CHECK (org_type IN ('UN_AGENCY','INGO','NGO','GOVERNMENT','COMMUNITY')),
  country_id     NUMBER NOT NULL CONSTRAINT fk_org_country REFERENCES countries(country_id),
  status         VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL CONSTRAINT ck_org_status CHECK (status IN ('ACTIVE','INACTIVE')),
  registered_on  DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE users_account (
  user_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_users PRIMARY KEY,
  username        VARCHAR2(40)  NOT NULL CONSTRAINT uq_users_username UNIQUE,
  full_name       VARCHAR2(120) NOT NULL,
  password_salt   VARCHAR2(32)  NOT NULL,
  password_hash   VARCHAR2(64)  NOT NULL,
  role_id         NUMBER NOT NULL CONSTRAINT fk_users_role REFERENCES roles(role_id),
  org_id          NUMBER CONSTRAINT fk_users_org REFERENCES organisations(org_id),
  country_id      NUMBER CONSTRAINT fk_users_country REFERENCES countries(country_id),
  status          VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','INACTIVE','LOCKED')),
  failed_attempts NUMBER(2) DEFAULT 0 NOT NULL,
  last_login      DATE,
  created_on      DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE user_sessions (
  session_token  VARCHAR2(64) NOT NULL CONSTRAINT pk_user_sessions PRIMARY KEY,
  user_id        NUMBER NOT NULL CONSTRAINT fk_sess_user REFERENCES users_account(user_id),
  created_on     DATE DEFAULT SYSDATE NOT NULL,
  expires_on     DATE NOT NULL
);

CREATE TABLE system_settings (
  setting_key    VARCHAR2(40) NOT NULL CONSTRAINT pk_system_settings PRIMARY KEY,
  setting_value  VARCHAR2(200) NOT NULL,
  description    VARCHAR2(300)
);

CREATE TABLE measurement_units (
  unit_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_units PRIMARY KEY,
  unit_code      VARCHAR2(20) NOT NULL CONSTRAINT uq_units_code UNIQUE,
  unit_name      VARCHAR2(60) NOT NULL
);

CREATE TABLE assistance_categories (
  category_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_categories PRIMARY KEY,
  category_code  VARCHAR2(20) NOT NULL CONSTRAINT uq_categories_code UNIQUE,
  category_name  VARCHAR2(80) NOT NULL,
  pillar         VARCHAR2(10) NOT NULL CONSTRAINT ck_cat_pillar CHECK (pillar IN ('HEALTH','SOCIAL'))
);

-- ---------- Operations ----------
CREATE TABLE service_locations (
  location_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_locations PRIMARY KEY,
  location_name  VARCHAR2(160) NOT NULL,
  region_id      NUMBER NOT NULL CONSTRAINT fk_loc_region REFERENCES regions(region_id),
  location_type  VARCHAR2(20) NOT NULL CONSTRAINT ck_loc_type CHECK (location_type IN ('CAMP','SETTLEMENT','URBAN','TRANSIT','CLINIC_SITE')),
  is_active      CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_loc_active CHECK (is_active IN ('Y','N')),
  CONSTRAINT uq_loc_name UNIQUE (region_id, location_name)
);

CREATE TABLE programmes (
  programme_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_programmes PRIMARY KEY,
  org_id         NUMBER NOT NULL CONSTRAINT fk_prog_org REFERENCES organisations(org_id),
  programme_name VARCHAR2(160) NOT NULL,
  status         VARCHAR2(10) DEFAULT 'DRAFT' NOT NULL CONSTRAINT ck_prog_status CHECK (status IN ('DRAFT','APPROVED','CLOSED')),
  start_date     DATE NOT NULL,
  end_date       DATE,
  CONSTRAINT ck_prog_dates CHECK (end_date IS NULL OR end_date >= start_date),
  CONSTRAINT uq_prog_name UNIQUE (org_id, programme_name)
);

CREATE TABLE households (
  household_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_households PRIMARY KEY,
  household_code VARCHAR2(20) NOT NULL CONSTRAINT uq_hh_code UNIQUE,
  location_id    NUMBER NOT NULL CONSTRAINT fk_hh_location REFERENCES service_locations(location_id),
  household_size NUMBER(3) NOT NULL CONSTRAINT ck_hh_size CHECK (household_size BETWEEN 1 AND 40),
  is_synthetic   CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_hh_syn CHECK (is_synthetic IN ('Y','N'))
);

CREATE TABLE beneficiaries (
  beneficiary_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_beneficiaries PRIMARY KEY,
  beneficiary_code VARCHAR2(20) NOT NULL CONSTRAINT uq_ben_code UNIQUE,
  household_id     NUMBER NOT NULL CONSTRAINT fk_ben_household REFERENCES households(household_id),
  sex              CHAR(1) CONSTRAINT ck_ben_sex CHECK (sex IN ('F','M','U')),
  birth_year       NUMBER(4) CONSTRAINT ck_ben_birth CHECK (birth_year BETWEEN 1900 AND 2100),
  vulnerability    VARCHAR2(10) DEFAULT 'MEDIUM' NOT NULL CONSTRAINT ck_ben_vuln CHECK (vulnerability IN ('LOW','MEDIUM','HIGH','CRITICAL')),
  status           VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL CONSTRAINT ck_ben_status CHECK (status IN ('ACTIVE','MOVED','CLOSED')),
  registered_on    DATE DEFAULT SYSDATE NOT NULL,
  is_synthetic     CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_ben_syn CHECK (is_synthetic IN ('Y','N'))
);

CREATE TABLE medical_facilities (
  facility_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_facilities PRIMARY KEY,
  facility_name  VARCHAR2(160) NOT NULL,
  location_id    NUMBER NOT NULL CONSTRAINT fk_fac_location REFERENCES service_locations(location_id),
  org_id         NUMBER CONSTRAINT fk_fac_org REFERENCES organisations(org_id),
  facility_type  VARCHAR2(20) NOT NULL CONSTRAINT ck_fac_type CHECK (facility_type IN ('CLINIC','HOSPITAL','HEALTH_POST','MOBILE_UNIT')),
  bed_capacity   NUMBER(5) DEFAULT 0 NOT NULL CONSTRAINT ck_fac_beds CHECK (bed_capacity >= 0),
  CONSTRAINT uq_fac_name UNIQUE (location_id, facility_name)
);

CREATE TABLE health_needs (
  need_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_health_needs PRIMARY KEY,
  beneficiary_id NUMBER NOT NULL CONSTRAINT fk_hn_ben REFERENCES beneficiaries(beneficiary_id),
  category_id    NUMBER NOT NULL CONSTRAINT fk_hn_cat REFERENCES assistance_categories(category_id),
  location_id    NUMBER NOT NULL CONSTRAINT fk_hn_loc REFERENCES service_locations(location_id),
  severity       VARCHAR2(10) NOT NULL CONSTRAINT ck_hn_sev CHECK (severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
  status         VARCHAR2(12) DEFAULT 'OPEN' NOT NULL CONSTRAINT ck_hn_status CHECK (status IN ('OPEN','REFERRED','RESOLVED')),
  clinical_note  VARCHAR2(500),
  recorded_by    NUMBER NOT NULL CONSTRAINT fk_hn_user REFERENCES users_account(user_id),
  recorded_on    DATE DEFAULT SYSDATE NOT NULL,
  is_synthetic   CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_hn_syn CHECK (is_synthetic IN ('Y','N'))
);

CREATE TABLE medical_referrals (
  referral_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_referrals PRIMARY KEY,
  need_id        NUMBER NOT NULL CONSTRAINT fk_ref_need REFERENCES health_needs(need_id),
  from_facility  NUMBER CONSTRAINT fk_ref_from REFERENCES medical_facilities(facility_id),
  to_facility    NUMBER NOT NULL CONSTRAINT fk_ref_to REFERENCES medical_facilities(facility_id),
  referral_date  DATE DEFAULT SYSDATE NOT NULL,
  status         VARCHAR2(10) DEFAULT 'OPEN' NOT NULL CONSTRAINT ck_ref_status CHECK (status IN ('OPEN','CLOSED')),
  outcome        VARCHAR2(20) CONSTRAINT ck_ref_outcome CHECK (outcome IN ('TREATED','ADMITTED','TRANSFERRED','DECLINED','DECEASED','LOST_FOLLOWUP')),
  closing_date   DATE,
  created_by     NUMBER NOT NULL CONSTRAINT fk_ref_user REFERENCES users_account(user_id),
  CONSTRAINT ck_ref_closure CHECK (status = 'OPEN' OR (outcome IS NOT NULL AND closing_date IS NOT NULL AND closing_date >= referral_date))
);

CREATE TABLE assistance_requests (
  request_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_requests PRIMARY KEY,
  beneficiary_id NUMBER NOT NULL CONSTRAINT fk_req_ben REFERENCES beneficiaries(beneficiary_id),
  category_id    NUMBER NOT NULL CONSTRAINT fk_req_cat REFERENCES assistance_categories(category_id),
  programme_id   NUMBER NOT NULL CONSTRAINT fk_req_prog REFERENCES programmes(programme_id),
  location_id    NUMBER NOT NULL CONSTRAINT fk_req_loc REFERENCES service_locations(location_id),
  request_date   DATE DEFAULT SYSDATE NOT NULL,
  period_code    VARCHAR2(7) NOT NULL CONSTRAINT ck_req_period CHECK (REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]|1[0-2])$')),
  urgency        VARCHAR2(10) DEFAULT 'NORMAL' NOT NULL CONSTRAINT ck_req_urg CHECK (urgency IN ('LOW','NORMAL','HIGH','URGENT')),
  status         VARCHAR2(12) DEFAULT 'PENDING' NOT NULL CONSTRAINT ck_req_status CHECK (status IN ('PENDING','IN_PROGRESS','ADDRESSED','REJECTED')),
  addressed_date DATE,
  created_by     NUMBER NOT NULL CONSTRAINT fk_req_user REFERENCES users_account(user_id),
  is_synthetic   CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_req_syn CHECK (is_synthetic IN ('Y','N'))
);

CREATE TABLE assistance_distributions (
  distribution_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_distributions PRIMARY KEY,
  request_id        NUMBER CONSTRAINT fk_dist_req REFERENCES assistance_requests(request_id),
  beneficiary_id    NUMBER NOT NULL CONSTRAINT fk_dist_ben REFERENCES beneficiaries(beneficiary_id),
  category_id       NUMBER NOT NULL CONSTRAINT fk_dist_cat REFERENCES assistance_categories(category_id),
  programme_id      NUMBER NOT NULL CONSTRAINT fk_dist_prog REFERENCES programmes(programme_id),
  org_id            NUMBER NOT NULL CONSTRAINT fk_dist_org REFERENCES organisations(org_id),
  location_id       NUMBER NOT NULL CONSTRAINT fk_dist_loc REFERENCES service_locations(location_id),
  period_code       VARCHAR2(7) NOT NULL CONSTRAINT ck_dist_period CHECK (REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]|1[0-2])$')),
  quantity          NUMBER(12,2) NOT NULL CONSTRAINT ck_dist_qty CHECK (quantity > 0),
  unit_id           NUMBER NOT NULL CONSTRAINT fk_dist_unit REFERENCES measurement_units(unit_id),
  distribution_date DATE DEFAULT SYSDATE NOT NULL,
  is_exception      CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_dist_exc CHECK (is_exception IN ('Y','N')),
  exception_reason  VARCHAR2(300),
  recorded_by       NUMBER NOT NULL CONSTRAINT fk_dist_user REFERENCES users_account(user_id),
  is_synthetic      CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_dist_syn CHECK (is_synthetic IN ('Y','N')),
  CONSTRAINT ck_dist_exc_reason CHECK (is_exception = 'N' OR (exception_reason IS NOT NULL AND LENGTH(TRIM(exception_reason)) >= 10))
);

CREATE TABLE humanitarian_activities (
  activity_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_activities PRIMARY KEY,
  org_id         NUMBER NOT NULL CONSTRAINT fk_act_org REFERENCES organisations(org_id),
  programme_id   NUMBER NOT NULL CONSTRAINT fk_act_prog REFERENCES programmes(programme_id),
  location_id    NUMBER NOT NULL CONSTRAINT fk_act_loc REFERENCES service_locations(location_id),
  category_id    NUMBER NOT NULL CONSTRAINT fk_act_cat REFERENCES assistance_categories(category_id),
  activity_date  DATE NOT NULL,
  period_code    VARCHAR2(7) NOT NULL CONSTRAINT ck_act_period CHECK (REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]|1[0-2])$')),
  participants   NUMBER(8) NOT NULL CONSTRAINT ck_act_part CHECK (participants > 0),
  description    VARCHAR2(300),
  recorded_by    NUMBER NOT NULL CONSTRAINT fk_act_user REFERENCES users_account(user_id),
  is_synthetic   CHAR(1) DEFAULT 'Y' NOT NULL CONSTRAINT ck_act_syn CHECK (is_synthetic IN ('Y','N'))
);

-- ---------- Audit, alerts ----------
CREATE TABLE audit_log (
  audit_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit PRIMARY KEY,
  table_name     VARCHAR2(40) NOT NULL,
  operation      VARCHAR2(6)  NOT NULL CONSTRAINT ck_audit_op CHECK (operation IN ('INSERT','UPDATE','DELETE')),
  record_key     VARCHAR2(60) NOT NULL,
  app_user_id    NUMBER,
  db_user        VARCHAR2(60) NOT NULL,
  event_date     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  old_values     VARCHAR2(1000),
  new_values     VARCHAR2(1000)
);

CREATE TABLE notifications (
  notification_id NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_notifications PRIMARY KEY,
  region_id       NUMBER NOT NULL CONSTRAINT fk_notif_region REFERENCES regions(region_id),
  alert_type      VARCHAR2(30) NOT NULL CONSTRAINT ck_notif_type CHECK (alert_type IN ('UNMET_REQUESTS','SYSTEM')),
  message         VARCHAR2(300) NOT NULL,
  threshold_value NUMBER,
  actual_value    NUMBER,
  target_role     VARCHAR2(30) DEFAULT 'REGIONAL_COORD' NOT NULL,
  created_on      DATE DEFAULT SYSDATE NOT NULL,
  is_read         CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_notif_read CHECK (is_read IN ('Y','N'))
);

-- ---------- Real data pipeline (UNHCR) ----------
CREATE TABLE data_batches (
  batch_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_batches PRIMARY KEY,
  dataset_name    VARCHAR2(120) NOT NULL,
  source_name     VARCHAR2(120) NOT NULL,
  download_url    VARCHAR2(400) NOT NULL,
  licence         VARCHAR2(200),
  retrieval_date  DATE NOT NULL,
  raw_file_name   VARCHAR2(200),
  original_rows   NUMBER,
  accepted_rows   NUMBER,
  rejected_rows   NUMBER,
  production_rows NUMBER,
  cleaning_notes  VARCHAR2(1000),
  started_on      DATE,
  finished_on     DATE
);

CREATE TABLE stg_unhcr_population (
  stg_id               NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_unhcr PRIMARY KEY,
  batch_id             NUMBER NOT NULL CONSTRAINT fk_stg_batch REFERENCES data_batches(batch_id),
  source_row_no        NUMBER,
  year_raw             VARCHAR2(40),
  coa_name_raw         VARCHAR2(200),
  coa_iso_raw          VARCHAR2(40),
  coo_name_raw         VARCHAR2(200),
  coo_iso_raw          VARCHAR2(40),
  refugees_raw         VARCHAR2(40),
  asylum_seekers_raw   VARCHAR2(40),
  returned_refugees_raw VARCHAR2(40),
  idps_raw             VARCHAR2(40),
  returned_idps_raw    VARCHAR2(40),
  stateless_raw        VARCHAR2(40),
  ooc_raw              VARCHAR2(40),
  oip_raw              VARCHAR2(40),
  hst_raw              VARCHAR2(40),
  load_status          VARCHAR2(10) DEFAULT 'NEW' NOT NULL CONSTRAINT ck_stg_status CHECK (load_status IN ('NEW','ACCEPTED','REJECTED'))
);

CREATE TABLE unhcr_population (
  pop_id            NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_unhcr_pop PRIMARY KEY,
  batch_id          NUMBER NOT NULL CONSTRAINT fk_pop_batch REFERENCES data_batches(batch_id),
  data_year         NUMBER(4) NOT NULL CONSTRAINT ck_pop_year CHECK (data_year BETWEEN 1951 AND 2100),
  coa_country_id    NUMBER NOT NULL CONSTRAINT fk_pop_coa REFERENCES countries(country_id),
  coo_country_id    NUMBER NOT NULL CONSTRAINT fk_pop_coo REFERENCES countries(country_id),
  population_type   VARCHAR2(10) NOT NULL CONSTRAINT ck_pop_type CHECK (population_type IN ('REF','ASY','RET_REF','IDP','RET_IDP','STA','OOC','OIP','HST')),
  population_value  NUMBER(14) NOT NULL CONSTRAINT ck_pop_value CHECK (population_value >= 0),
  CONSTRAINT uq_pop_key UNIQUE (data_year, coa_country_id, coo_country_id, population_type)
);

CREATE TABLE rejected_records (
  reject_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected PRIMARY KEY,
  batch_id         NUMBER CONSTRAINT fk_rej_batch REFERENCES data_batches(batch_id),
  source_table     VARCHAR2(40) NOT NULL,
  source_row_id    NUMBER,
  raw_data         VARCHAR2(1000),
  rejection_reason VARCHAR2(60) NOT NULL,
  rejection_detail VARCHAR2(300),
  rejected_on      DATE DEFAULT SYSDATE NOT NULL
);


PROMPT ===== [2/23] indexes/01_indexes.sql =====
-- Rule 5 backstop: only ONE non-exception distribution per beneficiary/category/programme/period.
-- Exception rows (is_exception='Y') produce all-NULL keys and are therefore not indexed.
CREATE UNIQUE INDEX uq_dist_no_duplicate ON assistance_distributions (
  CASE WHEN is_exception = 'N' THEN beneficiary_id END,
  CASE WHEN is_exception = 'N' THEN category_id    END,
  CASE WHEN is_exception = 'N' THEN programme_id   END,
  CASE WHEN is_exception = 'N' THEN period_code    END);

-- Foreign-key / filter indexes
CREATE INDEX ix_loc_region      ON service_locations(region_id);
CREATE INDEX ix_ben_household   ON beneficiaries(household_id);
CREATE INDEX ix_hh_location     ON households(location_id);
CREATE INDEX ix_hn_ben          ON health_needs(beneficiary_id);
CREATE INDEX ix_hn_loc          ON health_needs(location_id);
CREATE INDEX ix_ref_need        ON medical_referrals(need_id);
CREATE INDEX ix_ref_status      ON medical_referrals(status);
CREATE INDEX ix_req_ben         ON assistance_requests(beneficiary_id);
CREATE INDEX ix_req_loc_status  ON assistance_requests(location_id, status);
CREATE INDEX ix_req_cat_status  ON assistance_requests(category_id, status);
CREATE INDEX ix_req_period      ON assistance_requests(period_code);
CREATE INDEX ix_dist_req        ON assistance_distributions(request_id);
CREATE INDEX ix_dist_loc_period ON assistance_distributions(location_id, period_code);
CREATE INDEX ix_act_org_period  ON humanitarian_activities(org_id, period_code);
CREATE INDEX ix_act_loc         ON humanitarian_activities(location_id);
CREATE INDEX ix_audit_table_dt  ON audit_log(table_name, event_date);
CREATE INDEX ix_notif_region    ON notifications(region_id, is_read);
CREATE INDEX ix_stg_batch_stat  ON stg_unhcr_population(batch_id, load_status);
CREATE INDEX ix_pop_year        ON unhcr_population(data_year);
CREATE INDEX ix_pop_coa_year    ON unhcr_population(coa_country_id, data_year);
CREATE INDEX ix_pop_coo         ON unhcr_population(coo_country_id);
CREATE INDEX ix_rej_batch       ON rejected_records(batch_id);


PROMPT ===== [3/23] tables/02_seed_reference_data.sql =====
-- Reference data. Operational names below are FICTIONAL / SYNTHETIC placeholders.
INSERT INTO roles (role_code, role_name, description) VALUES ('SYS_ADMIN','System Administrator','Accounts, roles, reference data, audit');
INSERT INTO roles (role_code, role_name, description) VALUES ('ORG_OFFICER','Humanitarian Organisation Officer','Programmes, locations, activities');
INSERT INTO roles (role_code, role_name, description) VALUES ('MEDICAL_OFFICER','Medical Officer','Health needs, referrals, health activities');
INSERT INTO roles (role_code, role_name, description) VALUES ('SOCIAL_WORKER','Social Worker','Social requests, distributions, follow-up');
INSERT INTO roles (role_code, role_name, description) VALUES ('REGIONAL_COORD','Regional Coordinator','Regional dashboards, alerts, reports');
INSERT INTO roles (role_code, role_name, description) VALUES ('DATA_ANALYST','Data Analyst','De-identified analytical views only');

INSERT INTO permissions (permission_code, description) VALUES ('USER_MANAGE','Create/deactivate accounts, assign roles');
INSERT INTO permissions (permission_code, description) VALUES ('REF_DATA_MANAGE','Manage countries/regions/settings');
INSERT INTO permissions (permission_code, description) VALUES ('AUDIT_READ','Read audit history');
INSERT INTO permissions (permission_code, description) VALUES ('PROGRAMME_WRITE','Register programmes and locations');
INSERT INTO permissions (permission_code, description) VALUES ('ACTIVITY_WRITE','Record humanitarian activities');
INSERT INTO permissions (permission_code, description) VALUES ('HEALTH_READ','Read identifiable medical information');
INSERT INTO permissions (permission_code, description) VALUES ('HEALTH_WRITE','Record health needs and referrals');
INSERT INTO permissions (permission_code, description) VALUES ('SOCIAL_READ','Read social-assistance records');
INSERT INTO permissions (permission_code, description) VALUES ('SOCIAL_WRITE','Record social requests and distributions');
INSERT INTO permissions (permission_code, description) VALUES ('DUPLICATE_EXCEPTION','Record documented duplicate-assistance exceptions');
INSERT INTO permissions (permission_code, description) VALUES ('REGION_REPORT','Regional dashboards and alerts');
INSERT INTO permissions (permission_code, description) VALUES ('ANALYTICS_READ','Read de-identified analytical views');

-- Role -> permission matrix (Rule 2). Medical has NO social write; Social has NO health read.
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='SYS_ADMIN'
  AND p.permission_code IN ('USER_MANAGE','REF_DATA_MANAGE','AUDIT_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='ORG_OFFICER'
  AND p.permission_code IN ('PROGRAMME_WRITE','ACTIVITY_WRITE','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='MEDICAL_OFFICER'
  AND p.permission_code IN ('HEALTH_READ','HEALTH_WRITE','ACTIVITY_WRITE','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='SOCIAL_WORKER'
  AND p.permission_code IN ('SOCIAL_READ','SOCIAL_WRITE','DUPLICATE_EXCEPTION','ACTIVITY_WRITE');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='REGIONAL_COORD'
  AND p.permission_code IN ('REGION_REPORT','SOCIAL_READ','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='DATA_ANALYST'
  AND p.permission_code IN ('ANALYTICS_READ');

INSERT INTO system_settings VALUES ('UNMET_THRESHOLD','50','Pending requests per region that trigger a coordinator alert');
INSERT INTO system_settings VALUES ('MAX_FAILED_LOGINS','5','Failed logins before account is LOCKED');
INSERT INTO system_settings VALUES ('SESSION_MINUTES','60','Web session lifetime');

INSERT INTO measurement_units (unit_code, unit_name) VALUES ('KG','Kilograms');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('LITRE','Litres');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('PIECE','Pieces / items');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('KIT','Kits');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('DOSE','Doses');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('SESSION','Sessions / visits');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('PLACE','School places');

INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('VACCINATION','Vaccination','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('NUTRITION','Nutrition monitoring','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('GEN_HEALTH','General medical care','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('FOOD','Food assistance','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('WATER','Clean water & sanitation','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('SHELTER','Shelter assistance','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('EDUCATION','Educational support','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('ESSENTIALS','Essential items','SOCIAL');

-- Great Lakes focus countries (ISO3). Other countries are added by the UNHCR cleaning procedure.
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('BDI','Burundi','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('COD','Dem. Rep. of the Congo','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('KEN','Kenya','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('RWA','Rwanda','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('SSD','South Sudan','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('TZA','United Rep. of Tanzania','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('UGA','Uganda','Y');

-- Operational regions (synthetic administrative areas used for operational demo data)
INSERT INTO regions (country_id, region_name) SELECT country_id,'Eastern Province'  FROM countries WHERE iso3_code='RWA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Southern Province' FROM countries WHERE iso3_code='RWA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Western Uganda'    FROM countries WHERE iso3_code='UGA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'West Nile'         FROM countries WHERE iso3_code='UGA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'North Kivu'        FROM countries WHERE iso3_code='COD';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Kigoma Region'     FROM countries WHERE iso3_code='TZA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Turkana County'    FROM countries WHERE iso3_code='KEN';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Ngozi Province'    FROM countries WHERE iso3_code='BDI';

-- Fictional organisations (SYNTHETIC)
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Relief Network','INGO', country_id FROM countries WHERE iso3_code='RWA';
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Health Alliance','NGO', country_id FROM countries WHERE iso3_code='UGA';
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Community Aid','COMMUNITY', country_id FROM countries WHERE iso3_code='COD';
COMMIT;


PROMPT ===== [4/23] packages/01_pkg_exceptions.sql =====
-- Custom exceptions mapped to ORA-20001..20010 (one per business rule / failure type)
CREATE OR REPLACE PACKAGE pkg_exceptions AS
  e_not_authenticated  EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_authenticated, -20001); -- Rule 1
  e_inactive_account   EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive_account,  -20002); -- Rule 1
  e_permission_denied  EXCEPTION; PRAGMA EXCEPTION_INIT(e_permission_denied, -20003); -- Rule 2
  e_out_of_scope       EXCEPTION; PRAGMA EXCEPTION_INIT(e_out_of_scope,      -20004); -- Rule 2
  e_duplicate_assist   EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate_assist,  -20005); -- Rule 5
  e_invalid_quantity   EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_quantity,  -20006); -- Rule 4
  e_invalid_closure    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_closure,   -20007); -- Rule 7
  e_invalid_context    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_context,   -20008); -- Rule 3
  e_invalid_data       EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_data,      -20009); -- Rule 8
  e_sensitive_data     EXCEPTION; PRAGMA EXCEPTION_INIT(e_sensitive_data,    -20010); -- Rule 6
END pkg_exceptions;
/


PROMPT ===== [5/23] packages/02_pkg_security.sql =====
-- Authentication, role/permission checks, geographic scope. (Rules 1, 2, 6)
CREATE OR REPLACE PACKAGE pkg_security AS
  g_user_id     NUMBER;
  g_username    VARCHAR2(40);
  g_role_code   VARCHAR2(30);
  g_org_id      NUMBER;
  g_country_id  NUMBER;
  g_system_job  VARCHAR2(60);          -- non-NULL only inside a trusted batch job

  FUNCTION  hash_password(p_salt IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2;
  PROCEDURE authenticate(p_username IN VARCHAR2, p_password IN VARCHAR2);
  PROCEDURE login_web(p_username IN VARCHAR2, p_password IN VARCHAR2,
                      p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2);
  PROCEDURE resume_session(p_token IN VARCHAR2);
  PROCEDURE logout(p_token IN VARCHAR2);
  PROCEDURE clear_session;
  PROCEDURE require_auth;
  FUNCTION  has_permission(p_code IN VARCHAR2) RETURN BOOLEAN;
  PROCEDURE require_permission(p_code IN VARCHAR2);
  FUNCTION  perm_flag(p_code IN VARCHAR2) RETURN NUMBER;              -- 1/0 wrapper, usable in SQL
  FUNCTION  in_scope_location(p_location_id IN NUMBER) RETURN NUMBER;   -- 1/0, usable in views
  PROCEDURE require_scope(p_location_id IN NUMBER);
  FUNCTION  in_scope_country(p_country_id IN NUMBER) RETURN NUMBER;   -- 1/0, usable in views
  FUNCTION  can_read_medical RETURN NUMBER;                             -- 1/0, usable in views
  FUNCTION  can_read_social  RETURN NUMBER;
  FUNCTION  can_read_analytics RETURN NUMBER;
  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER);
  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2);
  -- Trusted batch jobs only (loader, synthetic generator). Never grant to application roles.
  PROCEDURE begin_system_job(p_job IN VARCHAR2);
  PROCEDURE end_system_job;
END pkg_security;
/
CREATE OR REPLACE PACKAGE BODY pkg_security AS

  FUNCTION hash_password(p_salt IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN LOWER(RAWTOHEX(STANDARD_HASH(p_salt || p_password, 'SHA256')));
  END;

  PROCEDURE record_failed_login(p_user_id IN NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_max NUMBER;
  BEGIN
    SELECT TO_NUMBER(setting_value) INTO l_max FROM system_settings WHERE setting_key = 'MAX_FAILED_LOGINS';
    UPDATE users_account
       SET failed_attempts = failed_attempts + 1,
           status = CASE WHEN failed_attempts + 1 >= l_max THEN 'LOCKED' ELSE status END
     WHERE user_id = p_user_id;
    COMMIT;
  END;

  PROCEDURE clear_session IS
  BEGIN
    g_user_id := NULL; g_username := NULL; g_role_code := NULL;
    g_org_id := NULL; g_country_id := NULL; g_system_job := NULL;
  END;

  PROCEDURE load_user(p_user_id IN NUMBER) IS
  BEGIN
    SELECT u.user_id, u.username, r.role_code, u.org_id, u.country_id
      INTO g_user_id, g_username, g_role_code, g_org_id, g_country_id
      FROM users_account u JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;
  END;

  PROCEDURE authenticate(p_username IN VARCHAR2, p_password IN VARCHAR2) IS
    l_user users_account%ROWTYPE;
  BEGIN
    clear_session;
    BEGIN
      SELECT * INTO l_user FROM users_account WHERE username = LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Authentication failed: invalid username or password.');
    END;
    IF l_user.status <> 'ACTIVE' THEN                                           -- Rule 1
      RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_user.status || '. Contact the System Administrator.');
    END IF;
    IF hash_password(l_user.password_salt, p_password) <> l_user.password_hash THEN
      record_failed_login(l_user.user_id);
      RAISE_APPLICATION_ERROR(-20001, 'Authentication failed: invalid username or password.');
    END IF;
    UPDATE users_account SET failed_attempts = 0, last_login = SYSDATE WHERE user_id = l_user.user_id;
    load_user(l_user.user_id);
  END;

  PROCEDURE login_web(p_username IN VARCHAR2, p_password IN VARCHAR2,
                      p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2) IS
    l_minutes NUMBER;
  BEGIN
    authenticate(p_username, p_password);
    SELECT TO_NUMBER(setting_value) INTO l_minutes FROM system_settings WHERE setting_key = 'SESSION_MINUTES';
    p_token := LOWER(RAWTOHEX(STANDARD_HASH(RAWTOHEX(SYS_GUID()) || DBMS_RANDOM.STRING('X',32) || TO_CHAR(SYSTIMESTAMP,'FF9'), 'SHA256')));
    INSERT INTO user_sessions (session_token, user_id, expires_on)
    VALUES (p_token, g_user_id, SYSDATE + l_minutes / 1440);
    SELECT full_name INTO p_full_name FROM users_account WHERE user_id = g_user_id;
    p_role := g_role_code;
    COMMIT;
  END;

  PROCEDURE resume_session(p_token IN VARCHAR2) IS
    l_user_id NUMBER; l_status VARCHAR2(10);
  BEGIN
    clear_session;
    BEGIN
      SELECT s.user_id, u.status INTO l_user_id, l_status
        FROM user_sessions s JOIN users_account u ON u.user_id = s.user_id
       WHERE s.session_token = p_token AND s.expires_on > SYSDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Session expired or invalid. Please log in again.');
    END;
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_status || '.');
    END IF;
    load_user(l_user_id);
  END;

  PROCEDURE logout(p_token IN VARCHAR2) IS
  BEGIN
    DELETE FROM user_sessions WHERE session_token = p_token;
    COMMIT;
    clear_session;
  END;

  PROCEDURE require_auth IS
  BEGIN
    IF g_system_job IS NOT NULL THEN RETURN; END IF;
    IF g_user_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'Not authenticated. Log in first.');
    END IF;
    DECLARE l_status VARCHAR2(10);
    BEGIN
      SELECT status INTO l_status FROM users_account WHERE user_id = g_user_id;
      IF l_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_status || '. Access blocked.');
      END IF;
    END;
  END;

  FUNCTION has_permission(p_code IN VARCHAR2) RETURN BOOLEAN IS
    l_cnt NUMBER;
  BEGIN
    IF g_system_job IS NOT NULL THEN RETURN TRUE; END IF;
    IF g_user_id IS NULL THEN RETURN FALSE; END IF;
    SELECT COUNT(*) INTO l_cnt
      FROM users_account u
      JOIN role_permissions rp ON rp.role_id = u.role_id
      JOIN permissions p ON p.permission_id = rp.permission_id
     WHERE u.user_id = g_user_id AND u.status = 'ACTIVE' AND p.permission_code = p_code;
    RETURN l_cnt > 0;
  END;

  FUNCTION perm_flag(p_code IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission(p_code) THEN 1 ELSE 0 END;
  END;

  PROCEDURE require_permission(p_code IN VARCHAR2) IS
  BEGIN
    require_auth;
    IF NOT has_permission(p_code) THEN                                          -- Rule 2
      RAISE_APPLICATION_ERROR(-20003, 'Permission denied: role ' || NVL(g_role_code,'?') ||
                              ' lacks permission ' || p_code || '.');
    END IF;
  END;

  FUNCTION in_scope_location(p_location_id IN NUMBER) RETURN NUMBER IS
    l_country NUMBER;
  BEGIN
    IF g_system_job IS NOT NULL OR g_role_code = 'SYS_ADMIN' THEN RETURN 1; END IF;
    IF g_user_id IS NULL THEN RETURN 0; END IF;
    IF g_country_id IS NULL THEN RETURN CASE WHEN g_role_code = 'DATA_ANALYST' THEN 1 ELSE 0 END; END IF;
    SELECT r.country_id INTO l_country
      FROM service_locations l JOIN regions r ON r.region_id = l.region_id
     WHERE l.location_id = p_location_id;
    RETURN CASE WHEN l_country = g_country_id THEN 1 ELSE 0 END;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 0;
  END;

  PROCEDURE require_scope(p_location_id IN NUMBER) IS
  BEGIN
    IF in_scope_location(p_location_id) = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: location ' || p_location_id ||
                              ' is outside your authorised country.');
    END IF;
  END;

  FUNCTION in_scope_country(p_country_id IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF g_system_job IS NOT NULL OR g_role_code = 'SYS_ADMIN' THEN RETURN 1; END IF;
    IF g_user_id IS NULL THEN RETURN 0; END IF;
    IF g_country_id IS NULL THEN RETURN CASE WHEN g_role_code = 'DATA_ANALYST' THEN 1 ELSE 0 END; END IF;
    RETURN CASE WHEN g_country_id = p_country_id THEN 1 ELSE 0 END;
  END;

  FUNCTION can_read_medical RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('HEALTH_READ') THEN 1 ELSE 0 END;
  END;
  FUNCTION can_read_social RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('SOCIAL_READ') THEN 1 ELSE 0 END;
  END;
  FUNCTION can_read_analytics RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('ANALYTICS_READ') THEN 1 ELSE 0 END;
  END;

  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER) IS
    l_salt VARCHAR2(32); l_role NUMBER;
  BEGIN
    require_permission('USER_MANAGE');
    IF LENGTH(p_password) < 8 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Password must have at least 8 characters.');
    END IF;
    BEGIN
      SELECT role_id INTO l_role FROM roles WHERE role_code = p_role_code;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown role ' || p_role_code);
    END;
    l_salt := SUBSTR(LOWER(RAWTOHEX(STANDARD_HASH(RAWTOHEX(SYS_GUID()) || DBMS_RANDOM.STRING('X',16), 'SHA256'))), 1, 32);
    INSERT INTO users_account (username, full_name, password_salt, password_hash, role_id, org_id, country_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name, l_salt, hash_password(l_salt, p_password), l_role, p_org_id, p_country_id);
  END;

  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    require_permission('USER_MANAGE');
    UPDATE users_account
       SET status = p_status, failed_attempts = CASE WHEN p_status = 'ACTIVE' THEN 0 ELSE failed_attempts END
     WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'User not found: ' || p_username);
    END IF;
  END;

  PROCEDURE begin_system_job(p_job IN VARCHAR2) IS
  BEGIN
    g_system_job := p_job;
  END;
  PROCEDURE end_system_job IS
  BEGIN
    g_system_job := NULL;
  END;
END pkg_security;
/


PROMPT ===== [6/23] packages/03_pkg_audit.sql =====
-- Audit helper used by AFTER-row triggers (Trigger 1). Participates in the caller's transaction.
CREATE OR REPLACE PACKAGE pkg_audit AS
  PROCEDURE log_event(p_table IN VARCHAR2, p_op IN VARCHAR2, p_key IN VARCHAR2,
                      p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL);
END pkg_audit;
/
CREATE OR REPLACE PACKAGE BODY pkg_audit AS
  PROCEDURE log_event(p_table IN VARCHAR2, p_op IN VARCHAR2, p_key IN VARCHAR2,
                      p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (table_name, operation, record_key, app_user_id, db_user, old_values, new_values)
    VALUES (p_table, p_op, p_key, pkg_security.g_user_id,
            SYS_CONTEXT('USERENV','SESSION_USER'), SUBSTR(p_old,1,1000), SUBSTR(p_new,1,1000));
  END;
END pkg_audit;
/


PROMPT ===== [7/23] packages/04_pkg_assist.sql =====
-- Business operations enforcing Rules 2,3,4,5,7. Every public procedure authenticates + checks permission.
CREATE OR REPLACE PACKAGE pkg_assist AS
  PROCEDURE validate_context(p_programme_id IN NUMBER, p_location_id IN NUMBER);          -- Rule 3
  FUNCTION  is_duplicate(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                         p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN BOOLEAN;  -- Rule 5
  FUNCTION  is_duplicate_committed(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                         p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN NUMBER;   -- used by trigger
  PROCEDURE add_location(p_location_name IN VARCHAR2, p_region_id IN NUMBER, p_type IN VARCHAR2, p_location_id OUT NUMBER);
  PROCEDURE add_programme(p_name IN VARCHAR2, p_start IN DATE, p_end IN DATE, p_programme_id OUT NUMBER);
  PROCEDURE approve_programme(p_programme_id IN NUMBER);
  PROCEDURE record_request(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_programme_id IN NUMBER,
                           p_location_id IN NUMBER, p_urgency IN VARCHAR2, p_request_id OUT NUMBER);
  PROCEDURE record_distribution(p_request_id IN NUMBER, p_quantity IN NUMBER, p_unit_code IN VARCHAR2,
                                p_is_exception IN VARCHAR2 DEFAULT 'N', p_reason IN VARCHAR2 DEFAULT NULL,
                                p_distribution_id OUT NUMBER);
  PROCEDURE record_health_need(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_location_id IN NUMBER,
                               p_severity IN VARCHAR2, p_note IN VARCHAR2, p_need_id OUT NUMBER);
  PROCEDURE open_referral(p_need_id IN NUMBER, p_from_facility IN NUMBER, p_to_facility IN NUMBER, p_referral_id OUT NUMBER);
  PROCEDURE close_referral(p_referral_id IN NUMBER, p_outcome IN VARCHAR2, p_closing_date IN DATE);   -- Rule 7
  PROCEDURE record_activity(p_programme_id IN NUMBER, p_location_id IN NUMBER, p_category_id IN NUMBER,
                            p_activity_date IN DATE, p_participants IN NUMBER, p_description IN VARCHAR2,
                            p_activity_id OUT NUMBER);
  PROCEDURE refresh_unmet_alerts;                                                          -- used by Trigger 4
END pkg_assist;
/
CREATE OR REPLACE PACKAGE BODY pkg_assist AS

  FUNCTION period_of(p_date IN DATE) RETURN VARCHAR2 IS
  BEGIN RETURN TO_CHAR(p_date, 'YYYY-MM'); END;

  PROCEDURE validate_context(p_programme_id IN NUMBER, p_location_id IN NUMBER) IS
    l_prog_status VARCHAR2(10); l_org_id NUMBER; l_org_status VARCHAR2(10); l_loc_active CHAR(1);
  BEGIN
    BEGIN
      SELECT p.status, p.org_id, o.status INTO l_prog_status, l_org_id, l_org_status
        FROM programmes p JOIN organisations o ON o.org_id = p.org_id
       WHERE p.programme_id = p_programme_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' is not registered.');
    END;
    IF l_org_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Organisation of programme ' || p_programme_id || ' is not active.');
    END IF;
    IF l_prog_status <> 'APPROVED' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' is ' || l_prog_status || ', not APPROVED.');
    END IF;
    BEGIN
      SELECT is_active INTO l_loc_active FROM service_locations WHERE location_id = p_location_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20008, 'Location ' || p_location_id || ' does not exist.');
    END;
    IF l_loc_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Location ' || p_location_id || ' is inactive.');
    END IF;
    pkg_security.require_scope(p_location_id);
    IF pkg_security.g_org_id IS NOT NULL AND pkg_security.g_org_id <> l_org_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: programme belongs to another organisation.');
    END IF;
  END;

  FUNCTION is_duplicate(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                        p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN BOOLEAN IS
    l_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_cnt FROM assistance_distributions
     WHERE beneficiary_id = p_beneficiary_id AND category_id = p_category_id
       AND programme_id = p_programme_id AND period_code = p_period_code AND is_exception = 'N';
    RETURN l_cnt > 0;
  END;

  -- Autonomous read: safe to call from a row trigger on the same table (avoids ORA-04091 mutating table).
  FUNCTION is_duplicate_committed(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                        p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN NUMBER IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_cnt FROM assistance_distributions
     WHERE beneficiary_id = p_beneficiary_id AND category_id = p_category_id
       AND programme_id = p_programme_id AND period_code = p_period_code AND is_exception = 'N';
    ROLLBACK;
    RETURN CASE WHEN l_cnt > 0 THEN 1 ELSE 0 END;
  END;

  PROCEDURE add_location(p_location_name IN VARCHAR2, p_region_id IN NUMBER, p_type IN VARCHAR2, p_location_id OUT NUMBER) IS
    l_country NUMBER;
  BEGIN
    pkg_security.require_permission('PROGRAMME_WRITE');
    SELECT country_id INTO l_country FROM regions WHERE region_id = p_region_id;
    IF pkg_security.g_country_id IS NOT NULL AND pkg_security.g_country_id <> l_country THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: region is outside your authorised country.');
    END IF;
    INSERT INTO service_locations (location_name, region_id, location_type)
    VALUES (p_location_name, p_region_id, p_type) RETURNING location_id INTO p_location_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20008, 'Region ' || p_region_id || ' does not exist.');
  END;

  PROCEDURE add_programme(p_name IN VARCHAR2, p_start IN DATE, p_end IN DATE, p_programme_id OUT NUMBER) IS
  BEGIN
    pkg_security.require_permission('PROGRAMME_WRITE');
    IF pkg_security.g_org_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008, 'Your account is not linked to a registered organisation.');
    END IF;
    INSERT INTO programmes (org_id, programme_name, status, start_date, end_date)
    VALUES (pkg_security.g_org_id, p_name, 'DRAFT', p_start, p_end) RETURNING programme_id INTO p_programme_id;
  END;

  PROCEDURE approve_programme(p_programme_id IN NUMBER) IS
  BEGIN
    pkg_security.require_permission('REF_DATA_MANAGE');
    UPDATE programmes SET status = 'APPROVED' WHERE programme_id = p_programme_id AND status = 'DRAFT';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' not found or not in DRAFT status.');
    END IF;
  END;

  PROCEDURE record_request(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_programme_id IN NUMBER,
                           p_location_id IN NUMBER, p_urgency IN VARCHAR2, p_request_id OUT NUMBER) IS
    l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('SOCIAL_WRITE');
    validate_context(p_programme_id, p_location_id);
    BEGIN
      SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown assistance category ' || p_category_id);
    END;
    IF l_pillar <> 'SOCIAL' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Health categories are recorded by Medical Officers, not as social requests.');
    END IF;
    INSERT INTO assistance_requests (beneficiary_id, category_id, programme_id, location_id, period_code, urgency, created_by)
    VALUES (p_beneficiary_id, p_category_id, p_programme_id, p_location_id, period_of(SYSDATE),
            NVL(p_urgency,'NORMAL'), pkg_security.g_user_id) RETURNING request_id INTO p_request_id;
  END;

  PROCEDURE record_distribution(p_request_id IN NUMBER, p_quantity IN NUMBER, p_unit_code IN VARCHAR2,
                                p_is_exception IN VARCHAR2 DEFAULT 'N', p_reason IN VARCHAR2 DEFAULT NULL,
                                p_distribution_id OUT NUMBER) IS
    l_req assistance_requests%ROWTYPE; l_unit NUMBER; l_org NUMBER;
  BEGIN
    pkg_security.require_permission('SOCIAL_WRITE');
    -- Rule 4: positive quantity + defined unit
    IF p_quantity IS NULL OR p_quantity <= 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Quantity must be a positive number (received ' || NVL(TO_CHAR(p_quantity),'NULL') || ').');
    END IF;
    BEGIN
      SELECT unit_id INTO l_unit FROM measurement_units WHERE unit_code = UPPER(p_unit_code);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Unit "' || p_unit_code || '" is not a defined measurement unit.');
    END;
    BEGIN
      SELECT * INTO l_req FROM assistance_requests WHERE request_id = p_request_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Assistance request ' || p_request_id || ' not found.');
    END;
    validate_context(l_req.programme_id, l_req.location_id);                    -- Rules 2, 3
    SELECT org_id INTO l_org FROM programmes WHERE programme_id = l_req.programme_id;
    INSERT INTO assistance_distributions
      (request_id, beneficiary_id, category_id, programme_id, org_id, location_id, period_code,
       quantity, unit_id, is_exception, exception_reason, recorded_by)
    VALUES
      (l_req.request_id, l_req.beneficiary_id, l_req.category_id, l_req.programme_id, l_org, l_req.location_id,
       period_of(SYSDATE), p_quantity, l_unit, NVL(p_is_exception,'N'), p_reason, pkg_security.g_user_id)
    RETURNING distribution_id INTO p_distribution_id;
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN                                           -- backstop of Rule 5
    RAISE_APPLICATION_ERROR(-20005, 'Duplicate assistance blocked: this beneficiary already received this ' ||
                            'assistance type from this programme in this period. An authorised user may record an exception with a reason.');
  END;

  PROCEDURE record_health_need(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_location_id IN NUMBER,
                               p_severity IN VARCHAR2, p_note IN VARCHAR2, p_need_id OUT NUMBER) IS
    l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    pkg_security.require_scope(p_location_id);
    BEGIN
      SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown category ' || p_category_id);
    END;
    IF l_pillar <> 'HEALTH' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Medical Officers cannot record social-assistance categories.');
    END IF;
    INSERT INTO health_needs (beneficiary_id, category_id, location_id, severity, clinical_note, recorded_by)
    VALUES (p_beneficiary_id, p_category_id, p_location_id, p_severity, p_note, pkg_security.g_user_id)
    RETURNING need_id INTO p_need_id;
  END;

  PROCEDURE open_referral(p_need_id IN NUMBER, p_from_facility IN NUMBER, p_to_facility IN NUMBER, p_referral_id OUT NUMBER) IS
    l_loc NUMBER;
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    BEGIN
      SELECT location_id INTO l_loc FROM health_needs WHERE need_id = p_need_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Health need ' || p_need_id || ' not found.');
    END;
    pkg_security.require_scope(l_loc);
    INSERT INTO medical_referrals (need_id, from_facility, to_facility, created_by)
    VALUES (p_need_id, p_from_facility, p_to_facility, pkg_security.g_user_id)
    RETURNING referral_id INTO p_referral_id;
    UPDATE health_needs SET status = 'REFERRED' WHERE need_id = p_need_id;
  END;

  PROCEDURE close_referral(p_referral_id IN NUMBER, p_outcome IN VARCHAR2, p_closing_date IN DATE) IS
    l_loc NUMBER; l_need NUMBER;
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    IF p_outcome IS NULL OR p_closing_date IS NULL THEN                           -- Rule 7
      RAISE_APPLICATION_ERROR(-20007, 'A referral cannot be closed without an outcome and a closing date.');
    END IF;
    BEGIN
      SELECT n.location_id, n.need_id INTO l_loc, l_need
        FROM medical_referrals r JOIN health_needs n ON n.need_id = r.need_id
       WHERE r.referral_id = p_referral_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Referral ' || p_referral_id || ' not found.');
    END;
    pkg_security.require_scope(l_loc);
    UPDATE medical_referrals SET status = 'CLOSED', outcome = p_outcome, closing_date = p_closing_date
     WHERE referral_id = p_referral_id AND status = 'OPEN';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20007, 'Referral ' || p_referral_id || ' is already closed.');
    END IF;
    UPDATE health_needs SET status = 'RESOLVED' WHERE need_id = l_need;
  END;

  PROCEDURE record_activity(p_programme_id IN NUMBER, p_location_id IN NUMBER, p_category_id IN NUMBER,
                            p_activity_date IN DATE, p_participants IN NUMBER, p_description IN VARCHAR2,
                            p_activity_id OUT NUMBER) IS
    l_org NUMBER; l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('ACTIVITY_WRITE');
    validate_context(p_programme_id, p_location_id);
    IF p_participants IS NULL OR p_participants <= 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Participants must be a positive number.');
    END IF;
    SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    IF pkg_security.g_role_code = 'MEDICAL_OFFICER' AND l_pillar <> 'HEALTH' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Medical Officers may record health activities only.');
    ELSIF pkg_security.g_role_code = 'SOCIAL_WORKER' AND l_pillar <> 'SOCIAL' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Social Workers may record social activities only.');
    END IF;
    SELECT org_id INTO l_org FROM programmes WHERE programme_id = p_programme_id;
    INSERT INTO humanitarian_activities
      (org_id, programme_id, location_id, category_id, activity_date, period_code, participants, description, recorded_by)
    VALUES (l_org, p_programme_id, p_location_id, p_category_id, TRUNC(p_activity_date),
            period_of(p_activity_date), p_participants, p_description, pkg_security.g_user_id)
    RETURNING activity_id INTO p_activity_id;
  END;

  -- Trigger 4 logic: one alert per region whose PENDING/IN_PROGRESS requests exceed the threshold.
  PROCEDURE refresh_unmet_alerts IS
    l_threshold NUMBER;
  BEGIN
    SELECT TO_NUMBER(setting_value) INTO l_threshold FROM system_settings WHERE setting_key = 'UNMET_THRESHOLD';
    INSERT INTO notifications (region_id, alert_type, message, threshold_value, actual_value)
    SELECT x.region_id, 'UNMET_REQUESTS',
           'Unmet requests (' || x.cnt || ') exceed threshold (' || l_threshold || ') in region ' || x.region_name,
           l_threshold, x.cnt
      FROM (SELECT rg.region_id, rg.region_name, COUNT(*) AS cnt
              FROM assistance_requests ar
              JOIN service_locations sl ON sl.location_id = ar.location_id
              JOIN regions rg ON rg.region_id = sl.region_id
             WHERE ar.status IN ('PENDING','IN_PROGRESS')
             GROUP BY rg.region_id, rg.region_name
            HAVING COUNT(*) > l_threshold) x
     WHERE NOT EXISTS (SELECT 1 FROM notifications n
                        WHERE n.region_id = x.region_id AND n.alert_type = 'UNMET_REQUESTS' AND n.is_read = 'N');
  END;
END pkg_assist;
/


PROMPT ===== [8/23] packages/05_pkg_reports.sql =====
-- Reporting with explicit, parameterised cursors, cursor FOR loops, BULK COLLECT and DBMS_OUTPUT.
CREATE OR REPLACE PACKAGE pkg_reports AS
  FUNCTION  completion_rate(p_category_id IN NUMBER) RETURN NUMBER;          -- % ADDRESSED among non-rejected
  PROCEDURE regional_summary(p_country_iso IN VARCHAR2);                     -- parameterised cursor + FOR loop
  PROCEDURE completion_by_category;                                          -- explicit cursor OPEN/FETCH/CLOSE
  PROCEDURE top_host_countries(p_year IN NUMBER, p_top_n IN NUMBER DEFAULT 10); -- BULK COLLECT
END pkg_reports;
/
CREATE OR REPLACE PACKAGE BODY pkg_reports AS

  FUNCTION completion_rate(p_category_id IN NUMBER) RETURN NUMBER IS
    l_total NUMBER; l_done NUMBER;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    SELECT COUNT(*), COUNT(CASE WHEN status = 'ADDRESSED' THEN 1 END)
      INTO l_total, l_done
      FROM assistance_requests
     WHERE category_id = p_category_id AND status <> 'REJECTED';
    IF l_total = 0 THEN RETURN NULL; END IF;
    RETURN ROUND(100 * l_done / l_total, 1);
  END;

  PROCEDURE regional_summary(p_country_iso IN VARCHAR2) IS
    l_country_id NUMBER;
    -- parameterised cursor
    CURSOR c_region(p_cid NUMBER) IS
      SELECT rg.region_name,
             COUNT(ar.request_id) AS total_requests,
             COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) AS unmet
        FROM regions rg
        LEFT JOIN service_locations sl ON sl.region_id = rg.region_id
        LEFT JOIN assistance_requests ar ON ar.location_id = sl.location_id
       WHERE rg.country_id = p_cid
       GROUP BY rg.region_name
       ORDER BY unmet DESC;
  BEGIN
    pkg_security.require_permission('REGION_REPORT');
    SELECT country_id INTO l_country_id FROM countries WHERE iso3_code = UPPER(p_country_iso);
    IF pkg_security.g_country_id IS NOT NULL AND pkg_security.g_country_id <> l_country_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: ' || p_country_iso || ' is outside your authorised country.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Regional summary for ' || UPPER(p_country_iso));
    FOR r IN c_region(l_country_id) LOOP                                  -- cursor FOR loop
      DBMS_OUTPUT.PUT_LINE(RPAD(r.region_name, 24) || ' requests=' || r.total_requests || ' unmet=' || r.unmet);
    END LOOP;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20009, 'Unknown country code ' || p_country_iso);
  END;

  PROCEDURE completion_by_category IS
    CURSOR c_cat IS
      SELECT category_id, category_name FROM assistance_categories WHERE pillar = 'SOCIAL' ORDER BY category_name;
    l_id NUMBER; l_name VARCHAR2(80); l_rate NUMBER;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    OPEN c_cat;
    LOOP
      FETCH c_cat INTO l_id, l_name;
      EXIT WHEN c_cat%NOTFOUND;
      l_rate := completion_rate(l_id);
      DBMS_OUTPUT.PUT_LINE(RPAD(l_name, 28) || NVL(TO_CHAR(l_rate), 'n/a') || '% addressed');
    END LOOP;
    CLOSE c_cat;
  END;

  PROCEDURE top_host_countries(p_year IN NUMBER, p_top_n IN NUMBER DEFAULT 10) IS
    TYPE t_names IS TABLE OF VARCHAR2(120);
    TYPE t_vals  IS TABLE OF NUMBER;
    l_names t_names; l_vals t_vals;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    SELECT c.country_name, SUM(p.population_value)
      BULK COLLECT INTO l_names, l_vals
      FROM unhcr_population p JOIN countries c ON c.country_id = p.coa_country_id
     WHERE p.data_year = p_year
     GROUP BY c.country_name
     ORDER BY SUM(p.population_value) DESC
     FETCH FIRST p_top_n ROWS ONLY;
    IF l_names.COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No UNHCR data loaded for ' || p_year);
      RETURN;
    END IF;
    FOR i IN 1 .. l_names.COUNT LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(i, 2) || '. ' || RPAD(l_names(i), 34) || TO_CHAR(l_vals(i), '999,999,999,999'));
    END LOOP;
  END;
END pkg_reports;
/


PROMPT ===== [9/23] packages/06_pkg_data_clean.sql =====
-- UNHCR staging -> production cleaning. Rule 8 + BULK COLLECT / FORALL (SAVE EXCEPTIONS).
CREATE OR REPLACE PACKAGE pkg_data_clean AS
  g_bulk_limit CONSTANT PLS_INTEGER := 5000;
  FUNCTION  register_batch(p_dataset IN VARCHAR2, p_source IN VARCHAR2, p_url IN VARCHAR2,
                           p_licence IN VARCHAR2, p_retrieved IN DATE, p_raw_file IN VARCHAR2) RETURN NUMBER;
  PROCEDURE run_cleaning(p_batch_id IN NUMBER);
  PROCEDURE print_report(p_batch_id IN NUMBER);
END pkg_data_clean;
/
CREATE OR REPLACE PACKAGE BODY pkg_data_clean AS

  TYPE t_num IS TABLE OF NUMBER       INDEX BY PLS_INTEGER;
  TYPE t_vc  IS TABLE OF VARCHAR2(400) INDEX BY PLS_INTEGER;
  TYPE t_stg IS TABLE OF stg_unhcr_population%ROWTYPE;
  TYPE t_cache IS TABLE OF NUMBER INDEX BY VARCHAR2(3);
  g_cache t_cache;

  FUNCTION register_batch(p_dataset IN VARCHAR2, p_source IN VARCHAR2, p_url IN VARCHAR2,
                          p_licence IN VARCHAR2, p_retrieved IN DATE, p_raw_file IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    INSERT INTO data_batches (dataset_name, source_name, download_url, licence, retrieval_date, raw_file_name)
    VALUES (p_dataset, p_source, p_url, p_licence, p_retrieved, p_raw_file) RETURNING batch_id INTO l_id;
    RETURN l_id;
  END;

  FUNCTION get_country_id(p_iso IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    IF g_cache.EXISTS(p_iso) THEN RETURN g_cache(p_iso); END IF;
    SELECT country_id INTO l_id FROM countries WHERE iso3_code = p_iso;
    g_cache(p_iso) := l_id;
    RETURN l_id;
  END;

  -- Validate one staging row; returns TRUE when valid, else sets reason code + detail.
  FUNCTION validate_row(r IN stg_unhcr_population%ROWTYPE, p_reason OUT VARCHAR2, p_detail OUT VARCHAR2) RETURN BOOLEAN IS
    l_vals  SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(r.refugees_raw, r.asylum_seekers_raw, r.returned_refugees_raw,
                 r.idps_raw, r.returned_idps_raw, r.stateless_raw, r.ooc_raw, r.oip_raw, r.hst_raw);
    l_any BOOLEAN := FALSE;
    l_year NUMBER;
  BEGIN
    IF r.year_raw IS NULL THEN p_reason := 'MISSING_YEAR'; p_detail := 'year is empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.year_raw, '^[0-9]{4}$') THEN
      p_reason := 'INVALID_YEAR_FORMAT'; p_detail := 'year=' || r.year_raw; RETURN FALSE;
    END IF;
    l_year := TO_NUMBER(r.year_raw);
    IF l_year < 1951 OR l_year > EXTRACT(YEAR FROM SYSDATE) THEN
      p_reason := 'IMPOSSIBLE_YEAR'; p_detail := 'year=' || l_year; RETURN FALSE;
    END IF;
    IF r.coa_iso_raw IS NULL THEN p_reason := 'MISSING_COUNTRY_ASYLUM'; p_detail := 'coa_iso empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.coa_iso_raw, '^[A-Z]{3}$') THEN
      p_reason := 'INVALID_COUNTRY_CODE'; p_detail := 'coa_iso=' || r.coa_iso_raw; RETURN FALSE;
    END IF;
    IF r.coo_iso_raw IS NULL THEN p_reason := 'MISSING_COUNTRY_ORIGIN'; p_detail := 'coo_iso empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.coo_iso_raw, '^[A-Z]{3}$') THEN
      p_reason := 'INVALID_COUNTRY_CODE'; p_detail := 'coo_iso=' || r.coo_iso_raw; RETURN FALSE;
    END IF;
    FOR i IN 1 .. l_vals.COUNT LOOP
      IF l_vals(i) IS NOT NULL AND l_vals(i) <> '-' THEN
        IF REGEXP_LIKE(l_vals(i), '^-[0-9]+$') THEN
          p_reason := 'NEGATIVE_POPULATION'; p_detail := 'value=' || l_vals(i); RETURN FALSE;
        ELSIF NOT REGEXP_LIKE(l_vals(i), '^[0-9]{1,14}$') THEN
          p_reason := 'NON_NUMERIC_VALUE'; p_detail := 'value=' || SUBSTR(l_vals(i), 1, 40); RETURN FALSE;
        END IF;
        l_any := TRUE;
      END IF;
    END LOOP;
    IF NOT l_any THEN p_reason := 'NO_POPULATION_FIGURES'; p_detail := 'all figures empty'; RETURN FALSE; END IF;
    RETURN TRUE;
  END;

  PROCEDURE run_cleaning(p_batch_id IN NUMBER) IS
    CURSOR c_stg IS
      SELECT * FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'NEW' ORDER BY stg_id;
    l_rows   t_stg;
    l_reason VARCHAR2(60); l_detail VARCHAR2(300);
    l_notes  VARCHAR2(1000);
    l_norm   PLS_INTEGER; l_dups PLS_INTEGER;
    -- production arrays (parallel collections -> FORALL)
    p_year t_num; p_coa t_vc; p_coo t_vc; p_type t_vc; p_val t_num; p_stg t_num; p_n PLS_INTEGER;
    p_coa_id t_num; p_coo_id t_num;
    -- country merge arrays
    k_iso t_vc; k_name t_vc; k_n PLS_INTEGER;
    -- reject arrays
    j_stg t_num; j_reason t_vc; j_detail t_vc; j_raw t_vc; j_n PLS_INTEGER;
    -- staging status arrays
    s_ok t_num; s_ok_n PLS_INTEGER; s_bad t_num; s_bad_n PLS_INTEGER;
    l_figs  SYS.ODCIVARCHAR2LIST;
    l_types SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST('REF','ASY','RET_REF','IDP','RET_IDP','STA','OOC','OIP','HST');
    l_bulk_errors PLS_INTEGER;
    e_bulk EXCEPTION; PRAGMA EXCEPTION_INIT(e_bulk, -24381);
    l_err_idx PLS_INTEGER;
    l_total_prod NUMBER;
  BEGIN
    pkg_security.begin_system_job('UNHCR_CLEANING');
    UPDATE data_batches SET started_on = SYSDATE,
           original_rows = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id)
     WHERE batch_id = p_batch_id;

    -- 1. Normalise inconsistent formats (trim, upper-case ISO, strip thousands separators / blanks -> NULL)
    UPDATE stg_unhcr_population SET
        year_raw     = NULLIF(TRIM(year_raw), ''),
        coa_name_raw = NULLIF(TRIM(coa_name_raw), ''),
        coo_name_raw = NULLIF(TRIM(coo_name_raw), ''),
        coa_iso_raw  = NULLIF(UPPER(TRIM(coa_iso_raw)), ''),
        coo_iso_raw  = NULLIF(UPPER(TRIM(coo_iso_raw)), ''),
        refugees_raw          = NULLIF(REPLACE(REPLACE(TRIM(refugees_raw), ',', ''), ' ', ''), ''),
        asylum_seekers_raw    = NULLIF(REPLACE(REPLACE(TRIM(asylum_seekers_raw), ',', ''), ' ', ''), ''),
        returned_refugees_raw = NULLIF(REPLACE(REPLACE(TRIM(returned_refugees_raw), ',', ''), ' ', ''), ''),
        idps_raw              = NULLIF(REPLACE(REPLACE(TRIM(idps_raw), ',', ''), ' ', ''), ''),
        returned_idps_raw     = NULLIF(REPLACE(REPLACE(TRIM(returned_idps_raw), ',', ''), ' ', ''), ''),
        stateless_raw         = NULLIF(REPLACE(REPLACE(TRIM(stateless_raw), ',', ''), ' ', ''), ''),
        ooc_raw               = NULLIF(REPLACE(REPLACE(TRIM(ooc_raw), ',', ''), ' ', ''), ''),
        oip_raw               = NULLIF(REPLACE(REPLACE(TRIM(oip_raw), ',', ''), ' ', ''), ''),
        hst_raw               = NULLIF(REPLACE(REPLACE(TRIM(hst_raw), ',', ''), ' ', ''), '')
     WHERE batch_id = p_batch_id AND load_status = 'NEW';
    l_norm := SQL%ROWCOUNT;

    -- 2. Duplicate keys (year + country of asylum + country of origin): keep first, reject the rest
    INSERT INTO rejected_records (batch_id, source_table, source_row_id, raw_data, rejection_reason, rejection_detail)
    SELECT p_batch_id, 'STG_UNHCR_POPULATION', stg_id,
           SUBSTR(year_raw || '|' || coa_iso_raw || '|' || coo_iso_raw || '|' || refugees_raw || '|' || idps_raw, 1, 1000),
           'DUPLICATE_KEY', 'same year/coa/coo already present in this batch'
      FROM (SELECT stg_id, year_raw, coa_iso_raw, coo_iso_raw, refugees_raw, idps_raw,
                   ROW_NUMBER() OVER (PARTITION BY year_raw, coa_iso_raw, coo_iso_raw ORDER BY stg_id) rn
              FROM stg_unhcr_population
             WHERE batch_id = p_batch_id AND load_status = 'NEW'
               AND year_raw IS NOT NULL AND coa_iso_raw IS NOT NULL AND coo_iso_raw IS NOT NULL)
     WHERE rn > 1;
    l_dups := SQL%ROWCOUNT;
    UPDATE stg_unhcr_population SET load_status = 'REJECTED'
     WHERE stg_id IN (SELECT source_row_id FROM rejected_records
                       WHERE batch_id = p_batch_id AND rejection_reason = 'DUPLICATE_KEY')
       AND batch_id = p_batch_id;

    -- 3. Row validation with BULK COLLECT ... LIMIT, then FORALL loads
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_rows LIMIT g_bulk_limit;
      EXIT WHEN l_rows.COUNT = 0;
      p_n := 0; k_n := 0; j_n := 0; s_ok_n := 0; s_bad_n := 0;
      p_year.DELETE; p_coa_id.DELETE; p_coo_id.DELETE; p_coa.DELETE; p_coo.DELETE; p_type.DELETE; p_val.DELETE; p_stg.DELETE;
      k_iso.DELETE; k_name.DELETE; j_stg.DELETE; j_reason.DELETE; j_detail.DELETE; j_raw.DELETE;
      s_ok.DELETE; s_bad.DELETE;

      FOR i IN 1 .. l_rows.COUNT LOOP
        IF validate_row(l_rows(i), l_reason, l_detail) THEN
          s_ok_n := s_ok_n + 1; s_ok(s_ok_n) := l_rows(i).stg_id;
          k_n := k_n + 1; k_iso(k_n) := l_rows(i).coa_iso_raw; k_name(k_n) := NVL(l_rows(i).coa_name_raw, l_rows(i).coa_iso_raw);
          k_n := k_n + 1; k_iso(k_n) := l_rows(i).coo_iso_raw; k_name(k_n) := NVL(l_rows(i).coo_name_raw, l_rows(i).coo_iso_raw);
          l_figs := SYS.ODCIVARCHAR2LIST(l_rows(i).refugees_raw, l_rows(i).asylum_seekers_raw, l_rows(i).returned_refugees_raw,
                      l_rows(i).idps_raw, l_rows(i).returned_idps_raw, l_rows(i).stateless_raw,
                      l_rows(i).ooc_raw, l_rows(i).oip_raw, l_rows(i).hst_raw);
          FOR t IN 1 .. 9 LOOP                                  -- unpivot: one production row per reported figure
            IF l_figs(t) IS NOT NULL AND l_figs(t) <> '-' THEN
              p_n := p_n + 1;
              p_year(p_n) := TO_NUMBER(l_rows(i).year_raw);
              p_coa(p_n)  := l_rows(i).coa_iso_raw;
              p_coo(p_n)  := l_rows(i).coo_iso_raw;
              p_type(p_n) := l_types(t);
              p_val(p_n)  := TO_NUMBER(l_figs(t));
              p_stg(p_n)  := l_rows(i).stg_id;
            END IF;
          END LOOP;
        ELSE
          s_bad_n := s_bad_n + 1; s_bad(s_bad_n) := l_rows(i).stg_id;
          j_n := j_n + 1;
          j_stg(j_n) := l_rows(i).stg_id; j_reason(j_n) := l_reason; j_detail(j_n) := l_detail;
          j_raw(j_n) := SUBSTR(l_rows(i).year_raw || '|' || l_rows(i).coa_iso_raw || '|' || l_rows(i).coo_iso_raw || '|' ||
                               l_rows(i).refugees_raw || '|' || l_rows(i).idps_raw, 1, 1000);
        END IF;
      END LOOP;

      -- 3a. New countries (FORALL MERGE) so FK values exist
      IF k_n > 0 THEN
        FORALL i IN 1 .. k_n
          MERGE INTO countries c USING (SELECT k_iso(i) AS iso, k_name(i) AS nm FROM dual) s
             ON (c.iso3_code = s.iso)
           WHEN NOT MATCHED THEN INSERT (iso3_code, country_name) VALUES (s.iso, SUBSTR(s.nm, 1, 120));
      END IF;

      -- 3b. Production rows (FORALL INSERT ... SAVE EXCEPTIONS); country ids resolved first
      IF p_n > 0 THEN
        FOR i IN 1 .. p_n LOOP
          p_coa_id(i) := get_country_id(p_coa(i));
          p_coo_id(i) := get_country_id(p_coo(i));
        END LOOP;
        BEGIN
          FORALL i IN 1 .. p_n SAVE EXCEPTIONS
            INSERT INTO unhcr_population (batch_id, data_year, coa_country_id, coo_country_id, population_type, population_value)
            VALUES (p_batch_id, p_year(i), p_coa_id(i), p_coo_id(i), p_type(i), p_val(i));
        EXCEPTION WHEN e_bulk THEN
          l_bulk_errors := SQL%BULK_EXCEPTIONS.COUNT;
          FOR e IN 1 .. l_bulk_errors LOOP
            l_err_idx := SQL%BULK_EXCEPTIONS(e).ERROR_INDEX;
            s_bad_n := s_bad_n + 1; s_bad(s_bad_n) := p_stg(l_err_idx);
            j_n := j_n + 1;
            j_stg(j_n) := p_stg(l_err_idx);
            j_reason(j_n) := 'LOAD_ERROR';
            j_detail(j_n) := SUBSTR(SQLERRM(-SQL%BULK_EXCEPTIONS(e).ERROR_CODE), 1, 300);
            j_raw(j_n) := p_year(l_err_idx) || '|' || p_coa(l_err_idx) || '|' || p_coo(l_err_idx) || '|' || p_type(l_err_idx) || '|' || p_val(l_err_idx);
          END LOOP;
        END;
      END IF;

      -- 3c. Rejected rows + staging status (FORALL)
      IF j_n > 0 THEN
        FORALL i IN 1 .. j_n
          INSERT INTO rejected_records (batch_id, source_table, source_row_id, raw_data, rejection_reason, rejection_detail)
          VALUES (p_batch_id, 'STG_UNHCR_POPULATION', j_stg(i), j_raw(i), j_reason(i), j_detail(i));
      END IF;
      IF s_ok_n > 0 THEN
        FORALL i IN 1 .. s_ok_n UPDATE stg_unhcr_population SET load_status = 'ACCEPTED' WHERE stg_id = s_ok(i);
      END IF;
      IF s_bad_n > 0 THEN
        FORALL i IN 1 .. s_bad_n UPDATE stg_unhcr_population SET load_status = 'REJECTED' WHERE stg_id = s_bad(i);
      END IF;
      COMMIT;
    END LOOP;
    CLOSE c_stg;

    -- 4. Batch statistics + cleaning notes
    SELECT COUNT(*) INTO l_total_prod FROM unhcr_population WHERE batch_id = p_batch_id;
    l_notes := 'Normalised formats on ' || l_norm || ' rows (trim, upper-case ISO3, remove separators, blank->NULL); ' ||
               l_dups || ' duplicate keys rejected; "-" figures treated as not reported; ' ||
               'UNHCR pseudo-codes (e.g. UKN, VAR, STA) accepted as reference entries; rows unpivoted into 9 population types.';
    UPDATE data_batches b SET
           accepted_rows   = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'ACCEPTED'),
           rejected_rows   = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'REJECTED'),
           production_rows = l_total_prod,
           cleaning_notes  = l_notes,
           finished_on     = SYSDATE
     WHERE batch_id = p_batch_id;
    COMMIT;
    pkg_security.end_system_job;
  EXCEPTION WHEN OTHERS THEN
    IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
    pkg_security.end_system_job;
    ROLLBACK;
    RAISE;
  END;

  PROCEDURE print_report(p_batch_id IN NUMBER) IS
    b data_batches%ROWTYPE;
  BEGIN
    SELECT * INTO b FROM data_batches WHERE batch_id = p_batch_id;
    DBMS_OUTPUT.PUT_LINE('=== DATA-CLEANING REPORT, batch ' || p_batch_id || ' ===');
    DBMS_OUTPUT.PUT_LINE('Dataset        : ' || b.dataset_name);
    DBMS_OUTPUT.PUT_LINE('Source         : ' || b.source_name);
    DBMS_OUTPUT.PUT_LINE('URL            : ' || b.download_url);
    DBMS_OUTPUT.PUT_LINE('Licence        : ' || b.licence);
    DBMS_OUTPUT.PUT_LINE('Retrieved      : ' || TO_CHAR(b.retrieval_date, 'YYYY-MM-DD'));
    DBMS_OUTPUT.PUT_LINE('Raw file       : ' || b.raw_file_name);
    DBMS_OUTPUT.PUT_LINE('Original rows  : ' || b.original_rows);
    DBMS_OUTPUT.PUT_LINE('Accepted rows  : ' || b.accepted_rows);
    DBMS_OUTPUT.PUT_LINE('Rejected rows  : ' || b.rejected_rows);
    DBMS_OUTPUT.PUT_LINE('Production rows: ' || b.production_rows || ' (after unpivot)');
    DBMS_OUTPUT.PUT_LINE('Operations     : ' || b.cleaning_notes);
    DBMS_OUTPUT.PUT_LINE('--- rejection reasons ---');
    FOR r IN (SELECT rejection_reason, COUNT(*) n FROM rejected_records
               WHERE batch_id = p_batch_id GROUP BY rejection_reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.rejection_reason, 28) || r.n);
    END LOOP;
  END;
END pkg_data_clean;
/


PROMPT ===== [10/23] packages/07_pkg_session.sql =====
-- Thin facade: the ONLY security entry points granted to the web app / read-only AI account.
-- (pkg_security itself, which contains begin_system_job, is never granted to application accounts.)
CREATE OR REPLACE PACKAGE pkg_session AS
  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2,
                  p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2);
  PROCEDURE resume(p_token IN VARCHAR2);
  PROCEDURE logout(p_token IN VARCHAR2);
  PROCEDURE reset;
  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER);
  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2);
END pkg_session;
/
CREATE OR REPLACE PACKAGE BODY pkg_session AS
  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2,
                  p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2) IS
  BEGIN pkg_security.login_web(p_username, p_password, p_token, p_role, p_full_name); END;
  PROCEDURE resume(p_token IN VARCHAR2) IS BEGIN pkg_security.resume_session(p_token); END;
  PROCEDURE logout(p_token IN VARCHAR2) IS BEGIN pkg_security.logout(p_token); END;
  PROCEDURE reset IS BEGIN pkg_security.clear_session; END;
  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER) IS
  BEGIN pkg_security.create_user(p_username, p_full_name, p_password, p_role_code, p_org_id, p_country_id); END;
  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN pkg_security.set_user_status(p_username, p_status); END;
END pkg_session;
/


PROMPT ===== [11/23] packages/08_pkg_synth.sql =====
-- SYNTHETIC operational data generator. Every generated row has is_synthetic = 'Y'.
-- Real data: UNHCR aggregates only. Beneficiaries, requests, referrals etc. are NOT real people.
CREATE OR REPLACE PACKAGE pkg_synth AS
  PROCEDURE generate(p_households IN NUMBER DEFAULT 300, p_seed IN NUMBER DEFAULT 42);
END pkg_synth;
/
CREATE OR REPLACE PACKAGE BODY pkg_synth AS

  FUNCTION rnd(p_lo NUMBER, p_hi NUMBER) RETURN NUMBER IS
  BEGIN RETURN TRUNC(DBMS_RANDOM.VALUE(p_lo, p_hi + 1)); END;

  PROCEDURE generate(p_households IN NUMBER DEFAULT 300, p_seed IN NUMBER DEFAULT 42) IS
    TYPE t_ids IS TABLE OF NUMBER;
    l_loc t_ids; l_prog t_ids; l_soc t_ids; l_hlt t_ids; l_fac t_ids;
    l_admin NUMBER; l_hh NUMBER; l_ben NUMBER; l_req NUMBER; l_dist NUMBER; l_need NUMBER; l_refid NUMBER;
    l_date DATE; l_cat NUMBER; l_progid NUMBER; l_locid NUMBER; l_unit NUMBER;
    l_status VARCHAR2(10);
    l_n_ben NUMBER; l_size NUMBER; l_sex CHAR(1); l_birth NUMBER; l_vuln VARCHAR2(10); l_urg VARCHAR2(10); l_qty NUMBER; l_sev VARCHAR2(10); l_out VARCHAR2(20);
    l_fid NUMBER; l_hhcode VARCHAR2(20); l_maxhh NUMBER; l_hcat NUMBER; l_part NUMBER; l_acat NUMBER;
  BEGIN
    pkg_security.begin_system_job('SYNTHETIC_GENERATOR');
    DBMS_RANDOM.SEED(p_seed);
    EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert DISABLE';   -- run once at the end instead of per statement

    SELECT MIN(user_id) INTO l_admin FROM users_account;
    IF l_admin IS NULL THEN RAISE_APPLICATION_ERROR(-20009, 'Create demo users first (03_seed_demo_users.sql).'); END IF;

    -- Locations (2 per region) and one clinic + one hospital per region
    FOR r IN (SELECT region_id, region_name FROM regions) LOOP
      FOR k IN 1 .. 2 LOOP
        INSERT INTO service_locations (location_name, region_id, location_type)
        SELECT 'Site ' || CHR(64 + k) || ' - ' || r.region_name, r.region_id, CASE k WHEN 1 THEN 'CAMP' ELSE 'SETTLEMENT' END
          FROM dual WHERE NOT EXISTS (SELECT 1 FROM service_locations WHERE region_id = r.region_id AND location_name = 'Site ' || CHR(64 + k) || ' - ' || r.region_name);
      END LOOP;
    END LOOP;
    INSERT INTO medical_facilities (facility_name, location_id, org_id, facility_type, bed_capacity)
    SELECT 'Clinic ' || sl.location_name, sl.location_id, (SELECT MIN(org_id) FROM organisations), 'CLINIC', 20
      FROM service_locations sl WHERE NOT EXISTS (SELECT 1 FROM medical_facilities f WHERE f.location_id = sl.location_id);

    -- Two APPROVED programmes per organisation
    FOR o IN (SELECT org_id, org_name FROM organisations) LOOP
      FOR k IN 1 .. 2 LOOP
        INSERT INTO programmes (org_id, programme_name, status, start_date)
        SELECT o.org_id, 'Demo Programme ' || k || ' (' || o.org_name || ')', 'APPROVED', DATE '2023-01-01'
          FROM dual WHERE NOT EXISTS (SELECT 1 FROM programmes WHERE org_id = o.org_id AND programme_name = 'Demo Programme ' || k || ' (' || o.org_name || ')');
      END LOOP;
    END LOOP;

    SELECT location_id BULK COLLECT INTO l_loc  FROM service_locations WHERE is_active = 'Y';
    SELECT programme_id BULK COLLECT INTO l_prog FROM programmes WHERE status = 'APPROVED';
    SELECT category_id BULK COLLECT INTO l_soc  FROM assistance_categories WHERE pillar = 'SOCIAL';
    SELECT category_id BULK COLLECT INTO l_hlt  FROM assistance_categories WHERE pillar = 'HEALTH';
    SELECT facility_id BULK COLLECT INTO l_fac  FROM medical_facilities;
    SELECT unit_id INTO l_unit FROM measurement_units WHERE unit_code = 'KIT';

    FOR h IN 1 .. p_households LOOP
      l_locid := l_loc(rnd(1, l_loc.COUNT));
      SELECT NVL(MAX(household_id),0) INTO l_maxhh FROM households;
      l_hhcode := 'HH' || LPAD(TO_CHAR(h + l_maxhh), 7, '0'); l_size := rnd(1, 9);
      INSERT INTO households (household_code, location_id, household_size) VALUES (l_hhcode, l_locid, l_size)
      RETURNING household_id INTO l_hh;
      l_n_ben := rnd(1, 4);
      FOR b IN 1 .. l_n_ben LOOP
        l_sex := CASE rnd(0,2) WHEN 0 THEN 'F' WHEN 1 THEN 'M' ELSE 'U' END; l_birth := rnd(1950, 2024);
        l_vuln := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'MEDIUM' WHEN 2 THEN 'HIGH' ELSE 'CRITICAL' END;
        INSERT INTO beneficiaries (beneficiary_code, household_id, sex, birth_year, vulnerability)
        VALUES ('B' || LPAD(TO_CHAR(l_hh * 10 + b), 8, '0'), l_hh, l_sex, l_birth, l_vuln)
        RETURNING beneficiary_id INTO l_ben;

        -- 1-3 social requests spread over the last 36 months
        FOR q IN 1 .. rnd(1, 3) LOOP
          l_date   := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -rnd(0, 35)) + rnd(0, 27);
          IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
          l_cat    := l_soc(rnd(1, l_soc.COUNT));
          l_progid := l_prog(rnd(1, l_prog.COUNT));
          l_urg := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'NORMAL' WHEN 2 THEN 'HIGH' ELSE 'URGENT' END;
          INSERT INTO assistance_requests (beneficiary_id, category_id, programme_id, location_id, request_date, period_code, urgency, created_by)
          VALUES (l_ben, l_cat, l_progid, l_locid, l_date, TO_CHAR(l_date, 'YYYY-MM'), l_urg, l_admin)
          RETURNING request_id INTO l_req;
          IF DBMS_RANDOM.VALUE < 0.6 THEN                       -- ~60% get assistance (trigger sets ADDRESSED)
            l_qty := rnd(1, 10);
            BEGIN
              INSERT INTO assistance_distributions (request_id, beneficiary_id, category_id, programme_id, org_id, location_id,
                                                    period_code, quantity, unit_id, distribution_date, recorded_by)
              SELECT l_req, l_ben, l_cat, l_progid, p.org_id, l_locid, TO_CHAR(l_date, 'YYYY-MM'), l_qty, l_unit, l_date, l_admin
                FROM programmes p WHERE p.programme_id = l_progid;
            EXCEPTION WHEN OTHERS THEN
              IF SQLCODE IN (-1, -20005) THEN NULL;             -- natural duplicate: correctly blocked (Rule 5)
              ELSE RAISE; END IF;
            END;
          END IF;
        END LOOP;

        -- ~35% of beneficiaries have a health need; ~50% of those are referred; ~60% of referrals closed
        IF DBMS_RANDOM.VALUE < 0.35 THEN
          l_date := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -rnd(0, 35)) + rnd(0, 27);
          IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
          l_hcat := l_hlt(rnd(1, l_hlt.COUNT));
          l_sev := CASE rnd(0,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'MEDIUM' WHEN 2 THEN 'HIGH' ELSE 'CRITICAL' END;
          INSERT INTO health_needs (beneficiary_id, category_id, location_id, severity, clinical_note, recorded_by, recorded_on)
          VALUES (l_ben, l_hcat, l_locid, l_sev, 'SYNTHETIC note', l_admin, l_date) RETURNING need_id INTO l_need;
          IF DBMS_RANDOM.VALUE < 0.5 THEN
            l_fid := l_fac(rnd(1, l_fac.COUNT));
            INSERT INTO medical_referrals (need_id, to_facility, referral_date, created_by)
            VALUES (l_need, l_fid, l_date, l_admin) RETURNING referral_id INTO l_refid;
            UPDATE health_needs SET status = 'REFERRED' WHERE need_id = l_need;
            IF DBMS_RANDOM.VALUE < 0.6 THEN
              l_out := CASE rnd(0,3) WHEN 0 THEN 'TREATED' WHEN 1 THEN 'ADMITTED' WHEN 2 THEN 'TRANSFERRED' ELSE 'TREATED' END;
              l_part := rnd(1, 20);
              UPDATE medical_referrals SET status = 'CLOSED', closing_date = l_date + l_part, outcome = l_out WHERE referral_id = l_refid;
              UPDATE health_needs SET status = 'RESOLVED' WHERE need_id = l_need;
            END IF;
          END IF;
        END IF;
      END LOOP;
    END LOOP;

    -- Monthly humanitarian activities: each programme x each location x random category, 36 months
    FOR m IN 0 .. 35 LOOP
      FOR pr IN (SELECT programme_id, org_id FROM programmes WHERE status = 'APPROVED') LOOP
        l_locid := l_loc(rnd(1, l_loc.COUNT));
        l_date  := ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -m) + rnd(0, 20);
        IF l_date > SYSDATE THEN l_date := TRUNC(SYSDATE); END IF;
        IF DBMS_RANDOM.VALUE < 0.5 THEN l_acat := l_soc(rnd(1, l_soc.COUNT)); ELSE l_acat := l_hlt(rnd(1, l_hlt.COUNT)); END IF;
        l_part := rnd(10, 400);
        INSERT INTO humanitarian_activities (org_id, programme_id, location_id, category_id, activity_date, period_code, participants, description, recorded_by)
        VALUES (pr.org_id, pr.programme_id, l_locid, l_acat, l_date, TO_CHAR(l_date, 'YYYY-MM'), l_part, 'SYNTHETIC activity', l_admin);
      END LOOP;
    END LOOP;

    EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert ENABLE';
    pkg_assist.refresh_unmet_alerts;
    COMMIT;
    pkg_security.end_system_job;
  EXCEPTION WHEN OTHERS THEN
    BEGIN EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert ENABLE'; EXCEPTION WHEN OTHERS THEN NULL; END;
    pkg_security.end_system_job;
    ROLLBACK;
    RAISE;
  END;
END pkg_synth;
/


PROMPT ===== [12/23] procedures/01_procedures.sql =====
-- Standalone stored procedures
CREATE OR REPLACE PROCEDURE sp_print_audit_trail(p_table IN VARCHAR2, p_days IN NUMBER DEFAULT 7) IS
  CURSOR c_aud(p_tab VARCHAR2, p_since DATE) IS               -- parameterised cursor
    SELECT audit_id, operation, record_key, app_user_id, TO_CHAR(event_date,'YYYY-MM-DD HH24:MI:SS') AS ts
      FROM audit_log WHERE table_name = UPPER(p_tab) AND event_date >= p_since ORDER BY audit_id DESC;
BEGIN
  pkg_security.require_permission('AUDIT_READ');
  FOR a IN c_aud(p_table, SYSDATE - p_days) LOOP
    DBMS_OUTPUT.PUT_LINE(a.ts || ' ' || a.operation || ' key=' || a.record_key || ' app_user=' || NVL(TO_CHAR(a.app_user_id),'-'));
  END LOOP;
END sp_print_audit_trail;
/
CREATE OR REPLACE PROCEDURE sp_unmet_needs_report(p_country_iso IN VARCHAR2) IS
  TYPE t_vc  IS TABLE OF VARCHAR2(160);
  TYPE t_num IS TABLE OF NUMBER;
  l_regions t_vc; l_unmet t_num;
BEGIN
  pkg_security.require_permission('REGION_REPORT');
  SELECT rg.region_name, COUNT(*)
    BULK COLLECT INTO l_regions, l_unmet
    FROM assistance_requests ar
    JOIN service_locations sl ON sl.location_id = ar.location_id
    JOIN regions rg ON rg.region_id = sl.region_id
    JOIN countries c ON c.country_id = rg.country_id
   WHERE c.iso3_code = UPPER(p_country_iso) AND ar.status IN ('PENDING','IN_PROGRESS')
     AND pkg_security.in_scope_location(ar.location_id) = 1
   GROUP BY rg.region_name ORDER BY COUNT(*) DESC;
  IF l_regions.COUNT = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No unmet requests visible for ' || p_country_iso);
  END IF;
  FOR i IN 1 .. l_regions.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(l_regions(i), 28) || l_unmet(i) || ' unmet');
  END LOOP;
END sp_unmet_needs_report;
/
CREATE OR REPLACE PROCEDURE sp_mark_alerts_read(p_region_id IN NUMBER) IS
BEGIN
  pkg_security.require_permission('REGION_REPORT');
  UPDATE notifications SET is_read = 'Y' WHERE region_id = p_region_id AND is_read = 'N';
END sp_mark_alerts_read;
/


PROMPT ===== [13/23] functions/01_functions.sql =====
-- Standalone functions
CREATE OR REPLACE FUNCTION fn_age_group(p_birth_year IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
  l_age NUMBER;
BEGIN
  IF p_birth_year IS NULL THEN RETURN 'UNKNOWN'; END IF;
  l_age := EXTRACT(YEAR FROM SYSDATE) - p_birth_year;
  RETURN CASE WHEN l_age < 5 THEN 'UNDER_5' WHEN l_age < 18 THEN 'CHILD_5_17'
              WHEN l_age < 60 THEN 'ADULT_18_59' ELSE 'OLDER_60_PLUS' END;
END fn_age_group;
/
CREATE OR REPLACE FUNCTION fn_is_valid_unit(p_unit_code IN VARCHAR2) RETURN NUMBER IS
  l_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_cnt FROM measurement_units WHERE unit_code = UPPER(p_unit_code);
  RETURN CASE WHEN l_cnt > 0 THEN 1 ELSE 0 END;
END fn_is_valid_unit;
/
CREATE OR REPLACE FUNCTION fn_pending_in_region(p_region_id IN NUMBER) RETURN NUMBER IS
  l_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_cnt
    FROM assistance_requests ar JOIN service_locations sl ON sl.location_id = ar.location_id
   WHERE sl.region_id = p_region_id AND ar.status IN ('PENDING','IN_PROGRESS');
  RETURN l_cnt;
END fn_pending_in_region;
/


PROMPT ===== [14/23] triggers/01_trg_audit.sql =====
-- TRIGGER 1: AUDIT. AFTER INSERT/UPDATE/DELETE, row-level. Generated by _generate_audit_triggers.py
-- Logs table, operation, key, application user, DB user, timestamp, old/new values. No sensitive columns.

CREATE OR REPLACE TRIGGER trg_aud_users_account
AFTER INSERT OR UPDATE OR DELETE ON users_account
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('USERS_ACCOUNT', 'INSERT', TO_CHAR(:NEW.user_id), NULL, 'username='||:NEW.username||'|role='||:NEW.role_id||'|status='||:NEW.status);
  ELSIF UPDATING THEN
    pkg_audit.log_event('USERS_ACCOUNT', 'UPDATE', TO_CHAR(:NEW.user_id), 'username='||:OLD.username||'|role='||:OLD.role_id||'|status='||:OLD.status, 'username='||:NEW.username||'|role='||:NEW.role_id||'|status='||:NEW.status);
  ELSE
    pkg_audit.log_event('USERS_ACCOUNT', 'DELETE', TO_CHAR(:OLD.user_id), 'username='||:OLD.username||'|role='||:OLD.role_id||'|status='||:OLD.status, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_programmes
AFTER INSERT OR UPDATE OR DELETE ON programmes
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('PROGRAMMES', 'INSERT', TO_CHAR(:NEW.programme_id), NULL, 'name='||:NEW.programme_name||'|status='||:NEW.status);
  ELSIF UPDATING THEN
    pkg_audit.log_event('PROGRAMMES', 'UPDATE', TO_CHAR(:NEW.programme_id), 'name='||:OLD.programme_name||'|status='||:OLD.status, 'name='||:NEW.programme_name||'|status='||:NEW.status);
  ELSE
    pkg_audit.log_event('PROGRAMMES', 'DELETE', TO_CHAR(:OLD.programme_id), 'name='||:OLD.programme_name||'|status='||:OLD.status, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_beneficiaries
AFTER INSERT OR UPDATE OR DELETE ON beneficiaries
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('BENEFICIARIES', 'INSERT', TO_CHAR(:NEW.beneficiary_id), NULL, 'vuln='||:NEW.vulnerability||'|status='||:NEW.status);
  ELSIF UPDATING THEN
    pkg_audit.log_event('BENEFICIARIES', 'UPDATE', TO_CHAR(:NEW.beneficiary_id), 'vuln='||:OLD.vulnerability||'|status='||:OLD.status, 'vuln='||:NEW.vulnerability||'|status='||:NEW.status);
  ELSE
    pkg_audit.log_event('BENEFICIARIES', 'DELETE', TO_CHAR(:OLD.beneficiary_id), 'vuln='||:OLD.vulnerability||'|status='||:OLD.status, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_health_needs
AFTER INSERT OR UPDATE OR DELETE ON health_needs
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('HEALTH_NEEDS', 'INSERT', TO_CHAR(:NEW.need_id), NULL, 'severity='||:NEW.severity||'|status='||:NEW.status);
  ELSIF UPDATING THEN
    pkg_audit.log_event('HEALTH_NEEDS', 'UPDATE', TO_CHAR(:NEW.need_id), 'severity='||:OLD.severity||'|status='||:OLD.status, 'severity='||:NEW.severity||'|status='||:NEW.status);
  ELSE
    pkg_audit.log_event('HEALTH_NEEDS', 'DELETE', TO_CHAR(:OLD.need_id), 'severity='||:OLD.severity||'|status='||:OLD.status, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_medical_referrals
AFTER INSERT OR UPDATE OR DELETE ON medical_referrals
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('MEDICAL_REFERRALS', 'INSERT', TO_CHAR(:NEW.referral_id), NULL, 'status='||:NEW.status||'|outcome='||:NEW.outcome||'|closed='||TO_CHAR(:NEW.closing_date,'YYYY-MM-DD'));
  ELSIF UPDATING THEN
    pkg_audit.log_event('MEDICAL_REFERRALS', 'UPDATE', TO_CHAR(:NEW.referral_id), 'status='||:OLD.status||'|outcome='||:OLD.outcome||'|closed='||TO_CHAR(:OLD.closing_date,'YYYY-MM-DD'), 'status='||:NEW.status||'|outcome='||:NEW.outcome||'|closed='||TO_CHAR(:NEW.closing_date,'YYYY-MM-DD'));
  ELSE
    pkg_audit.log_event('MEDICAL_REFERRALS', 'DELETE', TO_CHAR(:OLD.referral_id), 'status='||:OLD.status||'|outcome='||:OLD.outcome||'|closed='||TO_CHAR(:OLD.closing_date,'YYYY-MM-DD'), NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_assistance_requests
AFTER INSERT OR UPDATE OR DELETE ON assistance_requests
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('ASSISTANCE_REQUESTS', 'INSERT', TO_CHAR(:NEW.request_id), NULL, 'status='||:NEW.status||'|category='||:NEW.category_id||'|loc='||:NEW.location_id);
  ELSIF UPDATING THEN
    pkg_audit.log_event('ASSISTANCE_REQUESTS', 'UPDATE', TO_CHAR(:NEW.request_id), 'status='||:OLD.status||'|category='||:OLD.category_id||'|loc='||:OLD.location_id, 'status='||:NEW.status||'|category='||:NEW.category_id||'|loc='||:NEW.location_id);
  ELSE
    pkg_audit.log_event('ASSISTANCE_REQUESTS', 'DELETE', TO_CHAR(:OLD.request_id), 'status='||:OLD.status||'|category='||:OLD.category_id||'|loc='||:OLD.location_id, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_assistance_distributio
AFTER INSERT OR UPDATE OR DELETE ON assistance_distributions
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('ASSISTANCE_DISTRIBUTIONS', 'INSERT', TO_CHAR(:NEW.distribution_id), NULL, 'qty='||:NEW.quantity||'|exception='||:NEW.is_exception||'|req='||:NEW.request_id);
  ELSIF UPDATING THEN
    pkg_audit.log_event('ASSISTANCE_DISTRIBUTIONS', 'UPDATE', TO_CHAR(:NEW.distribution_id), 'qty='||:OLD.quantity||'|exception='||:OLD.is_exception||'|req='||:OLD.request_id, 'qty='||:NEW.quantity||'|exception='||:NEW.is_exception||'|req='||:NEW.request_id);
  ELSE
    pkg_audit.log_event('ASSISTANCE_DISTRIBUTIONS', 'DELETE', TO_CHAR(:OLD.distribution_id), 'qty='||:OLD.quantity||'|exception='||:OLD.is_exception||'|req='||:OLD.request_id, NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_aud_humanitarian_activitie
AFTER INSERT OR UPDATE OR DELETE ON humanitarian_activities
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_event('HUMANITARIAN_ACTIVITIES', 'INSERT', TO_CHAR(:NEW.activity_id), NULL, 'participants='||:NEW.participants||'|prog='||:NEW.programme_id);
  ELSIF UPDATING THEN
    pkg_audit.log_event('HUMANITARIAN_ACTIVITIES', 'UPDATE', TO_CHAR(:NEW.activity_id), 'participants='||:OLD.participants||'|prog='||:OLD.programme_id, 'participants='||:NEW.participants||'|prog='||:NEW.programme_id);
  ELSE
    pkg_audit.log_event('HUMANITARIAN_ACTIVITIES', 'DELETE', TO_CHAR(:OLD.activity_id), 'participants='||:OLD.participants||'|prog='||:OLD.programme_id, NULL);
  END IF;
END;
/


PROMPT ===== [15/23] triggers/02_trg_access_guards.sql =====
-- Database-level access guards (Rules 1, 2): enforce roles even if the UI is bypassed.
-- Medical Officers cannot touch social-assistance tables; Social Workers cannot touch medical tables.
CREATE OR REPLACE TRIGGER trg_guard_health_needs
BEFORE INSERT OR UPDATE OR DELETE ON health_needs
BEGIN
  pkg_security.require_permission('HEALTH_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_referrals
BEFORE INSERT OR UPDATE OR DELETE ON medical_referrals
BEGIN
  pkg_security.require_permission('HEALTH_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_requests
BEFORE INSERT OR UPDATE OR DELETE ON assistance_requests
BEGIN
  pkg_security.require_permission('SOCIAL_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_distributions
BEFORE INSERT OR UPDATE OR DELETE ON assistance_distributions
BEGIN
  pkg_security.require_permission('SOCIAL_WRITE');
END;
/


PROMPT ===== [16/23] triggers/03_trg_duplicate_assistance.sql =====
-- TRIGGER 2: DUPLICATE ASSISTANCE (Rule 5). BEFORE INSERT, row-level on ASSISTANCE_DISTRIBUTIONS.
-- Normal rows: blocked (ORA-20005) if a committed non-exception row exists for the same
-- beneficiary + category + programme + period. Exception rows: need DUPLICATE_EXCEPTION permission + reason.
-- Same-transaction duplicates are caught by unique index uq_dist_no_duplicate (-> ORA-20005 via pkg_assist).
CREATE OR REPLACE TRIGGER trg_dist_duplicate
BEFORE INSERT ON assistance_distributions
FOR EACH ROW
BEGIN
  IF :NEW.is_exception = 'Y' THEN
    pkg_security.require_permission('DUPLICATE_EXCEPTION');
    IF :NEW.exception_reason IS NULL OR LENGTH(TRIM(:NEW.exception_reason)) < 10 THEN
      RAISE_APPLICATION_ERROR(-20005, 'A duplicate-assistance exception requires a documented reason (min. 10 characters).');
    END IF;
  ELSIF pkg_assist.is_duplicate_committed(:NEW.beneficiary_id, :NEW.category_id, :NEW.programme_id, :NEW.period_code) = 1 THEN
    RAISE_APPLICATION_ERROR(-20005, 'Duplicate assistance blocked: same beneficiary, assistance type, programme and period. ' ||
                                    'Record an authorised exception with a reason if justified.');
  END IF;
END;
/


PROMPT ===== [17/23] triggers/04_trg_request_status.sql =====
-- TRIGGER 3: REQUEST STATUS. AFTER INSERT, row-level on ASSISTANCE_DISTRIBUTIONS.
-- Marks the linked request ADDRESSED when assistance is recorded.
CREATE OR REPLACE TRIGGER trg_dist_update_request
AFTER INSERT ON assistance_distributions
FOR EACH ROW
WHEN (NEW.request_id IS NOT NULL)
BEGIN
  UPDATE assistance_requests
     SET status = 'ADDRESSED', addressed_date = NVL(addressed_date, SYSDATE)
   WHERE request_id = :NEW.request_id AND status IN ('PENDING','IN_PROGRESS');
END;
/


PROMPT ===== [18/23] triggers/05_trg_unmet_alert.sql =====
-- TRIGGER 4: UNMET-NEEDS ALERT. AFTER INSERT, statement-level on ASSISTANCE_REQUESTS.
-- Creates one unread alert per region whose unmet requests exceed SYSTEM_SETTINGS.UNMET_THRESHOLD.
CREATE OR REPLACE TRIGGER trg_req_unmet_alert
AFTER INSERT ON assistance_requests
BEGIN
  pkg_assist.refresh_unmet_alerts;
END;
/


PROMPT ===== [19/23] triggers/06_trg_referral_closure.sql =====
-- Rule 7 (friendly error before the CHECK constraint ck_ref_closure fires).
CREATE OR REPLACE TRIGGER trg_ref_closure
BEFORE INSERT OR UPDATE OF status, outcome, closing_date ON medical_referrals
FOR EACH ROW
BEGIN
  IF :NEW.status = 'CLOSED' AND (:NEW.outcome IS NULL OR :NEW.closing_date IS NULL) THEN
    RAISE_APPLICATION_ERROR(-20007, 'A referral cannot be closed without an outcome and a closing date.');
  END IF;
END;
/


PROMPT ===== [20/23] views/01_views.sql =====
-- Rule 6: analysis uses de-identified, permission-gated views. Identifiable views are gated by role.
-- Each view filters with pkg_security.* so an unauthenticated / unauthorised session sees ZERO rows.

-- ===== Public UNHCR aggregates (no personal data) =====
CREATE OR REPLACE VIEW v_an_population_by_type AS
SELECT p.data_year, ca.iso3_code AS asylum_iso3, ca.country_name AS asylum_country, ca.is_great_lakes,
       p.population_type, SUM(p.population_value) AS total_population
  FROM unhcr_population p JOIN countries ca ON ca.country_id = p.coa_country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1
 GROUP BY p.data_year, ca.iso3_code, ca.country_name, ca.is_great_lakes, p.population_type;

-- "Displaced" = refugees (REF) + asylum-seekers (ASY) + IDPs (IDP) + other people in need of international protection (OIP).
-- Returnees, stateless, others of concern and host-community figures are reported separately, not added here.
CREATE OR REPLACE VIEW v_an_population_by_country AS
SELECT data_year, asylum_iso3, asylum_country, is_great_lakes, SUM(total_population) AS total_displaced
  FROM v_an_population_by_type
 WHERE population_type IN ('REF','ASY','IDP','OIP')
 GROUP BY data_year, asylum_iso3, asylum_country, is_great_lakes;

CREATE OR REPLACE VIEW v_an_origin_by_asylum AS
SELECT p.data_year, ca.iso3_code AS asylum_iso3, ca.country_name AS asylum_country,
       co.iso3_code AS origin_iso3, co.country_name AS origin_country, SUM(p.population_value) AS total_population
  FROM unhcr_population p
  JOIN countries ca ON ca.country_id = p.coa_country_id
  JOIN countries co ON co.country_id = p.coo_country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1
 GROUP BY p.data_year, ca.iso3_code, ca.country_name, co.iso3_code, co.country_name;

-- ===== De-identified operational aggregates (no beneficiary identifiers) =====
CREATE OR REPLACE VIEW v_an_requests_summary AS
SELECT ac.category_code, ac.category_name, ac.pillar, c.iso3_code AS country_iso3, rg.region_name,
       ar.period_code, ar.status, COUNT(*) AS request_count
  FROM assistance_requests ar
  JOIN assistance_categories ac ON ac.category_id = ar.category_id
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY ac.category_code, ac.category_name, ac.pillar, c.iso3_code, rg.region_name, ar.period_code, ar.status;

CREATE OR REPLACE VIEW v_an_activities_summary AS
SELECT o.org_name, ac.category_name, ac.pillar, c.iso3_code AS country_iso3, rg.region_name, sl.location_name,
       a.period_code, COUNT(*) AS activity_count, SUM(a.participants) AS participants
  FROM humanitarian_activities a
  JOIN organisations o ON o.org_id = a.org_id
  JOIN assistance_categories ac ON ac.category_id = a.category_id
  JOIN service_locations sl ON sl.location_id = a.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(a.location_id) = 1
 GROUP BY o.org_name, ac.category_name, ac.pillar, c.iso3_code, rg.region_name, sl.location_name, a.period_code;

CREATE OR REPLACE VIEW v_an_unmet_by_region AS
SELECT c.iso3_code AS country_iso3, rg.region_name,
       COUNT(*) AS total_requests,
       COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) AS unmet_requests,
       ROUND(100 * COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) / COUNT(*), 1) AS unmet_pct
  FROM assistance_requests ar
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name;

CREATE OR REPLACE VIEW v_an_health_needs_summary AS
SELECT c.iso3_code AS country_iso3, rg.region_name, sl.location_name, ac.category_name, hn.severity, COUNT(*) AS need_count
  FROM health_needs hn
  JOIN assistance_categories ac ON ac.category_id = hn.category_id
  JOIN service_locations sl ON sl.location_id = hn.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name, sl.location_name, ac.category_name, hn.severity;

CREATE OR REPLACE VIEW v_an_location_needs AS      -- Q3: recorded health + social needs per location
SELECT country_iso3, region_name, location_name, SUM(need_count) AS recorded_needs, 'HEALTH' AS pillar
  FROM v_an_health_needs_summary GROUP BY country_iso3, region_name, location_name
UNION ALL
SELECT c.iso3_code, rg.region_name, sl.location_name, COUNT(*), 'SOCIAL'
  FROM assistance_requests ar
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name, sl.location_name;

-- ===== Identifiable, role-gated views =====
CREATE OR REPLACE VIEW v_med_health_needs AS      -- Medical Officer only (HEALTH_READ)
SELECT hn.need_id, b.beneficiary_code, ac.category_name, sl.location_name, hn.severity, hn.status, hn.clinical_note, hn.recorded_on
  FROM health_needs hn
  JOIN beneficiaries b ON b.beneficiary_id = hn.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = hn.category_id
  JOIN service_locations sl ON sl.location_id = hn.location_id
 WHERE (SELECT pkg_security.can_read_medical FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1;

CREATE OR REPLACE VIEW v_med_referrals AS
SELECT r.referral_id, r.need_id, b.beneficiary_code, ff.facility_name AS from_facility, tf.facility_name AS to_facility,
       r.referral_date, r.status, r.outcome, r.closing_date
  FROM medical_referrals r
  JOIN health_needs hn ON hn.need_id = r.need_id
  JOIN beneficiaries b ON b.beneficiary_id = hn.beneficiary_id
  LEFT JOIN medical_facilities ff ON ff.facility_id = r.from_facility
  JOIN medical_facilities tf ON tf.facility_id = r.to_facility
 WHERE (SELECT pkg_security.can_read_medical FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1;

CREATE OR REPLACE VIEW v_social_requests AS       -- Social Worker / Coordinator (SOCIAL_READ); NO medical columns
SELECT ar.request_id, b.beneficiary_code, ac.category_name, p.programme_name, sl.location_name,
       ar.request_date, ar.urgency, ar.status
  FROM assistance_requests ar
  JOIN beneficiaries b ON b.beneficiary_id = ar.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = ar.category_id
  JOIN programmes p ON p.programme_id = ar.programme_id
  JOIN service_locations sl ON sl.location_id = ar.location_id
 WHERE (SELECT pkg_security.can_read_social FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1;

CREATE OR REPLACE VIEW v_social_distributions AS
SELECT d.distribution_id, d.request_id, b.beneficiary_code, ac.category_name, d.period_code,
       d.quantity, u.unit_code, d.is_exception, d.exception_reason, d.distribution_date
  FROM assistance_distributions d
  JOIN beneficiaries b ON b.beneficiary_id = d.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = d.category_id
  JOIN measurement_units u ON u.unit_id = d.unit_id
 WHERE (SELECT pkg_security.can_read_social FROM dual) = 1 AND pkg_security.in_scope_location(d.location_id) = 1;

CREATE OR REPLACE VIEW v_regional_alerts AS
SELECT n.notification_id, c.iso3_code AS country_iso3, rg.region_name, n.alert_type, n.message,
       n.threshold_value, n.actual_value, n.created_on, n.is_read
  FROM notifications n JOIN regions rg ON rg.region_id = n.region_id JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.perm_flag('REGION_REPORT') FROM dual) = 1 AND pkg_security.in_scope_country(rg.country_id) = 1;

CREATE OR REPLACE VIEW v_audit_history AS
SELECT audit_id, table_name, operation, record_key, app_user_id, db_user, event_date, old_values, new_values
  FROM audit_log WHERE (SELECT pkg_security.perm_flag('AUDIT_READ') FROM dual) = 1;


PROMPT ===== [21/23] views/02_admin_views.sql =====
-- Admin view without password columns (replaces direct SELECT on USERS_ACCOUNT for the web app)
CREATE OR REPLACE VIEW v_admin_users AS
SELECT u.user_id, u.username, u.full_name, r.role_code, o.org_name, c.iso3_code AS country_iso3,
       u.status, u.failed_attempts, u.last_login
  FROM users_account u JOIN roles r ON r.role_id = u.role_id
  LEFT JOIN organisations o ON o.org_id = u.org_id
  LEFT JOIN countries c ON c.country_id = u.country_id
 WHERE (SELECT pkg_security.perm_flag('USER_MANAGE') FROM dual) = 1;
GRANT SELECT ON v_admin_users TO hca_app;


PROMPT ===== [22/23] tables/03_seed_demo_users.sql =====
-- Demo accounts (SYNTHETIC identities). Password for all: ChangeMe#2026  -> change before any real use.

DECLARE
  l_rwa NUMBER; l_uga NUMBER; l_org1 NUMBER; l_org2 NUMBER;
BEGIN
  pkg_security.begin_system_job('SEED_USERS');
  SELECT country_id INTO l_rwa FROM countries WHERE iso3_code = 'RWA';
  SELECT country_id INTO l_uga FROM countries WHERE iso3_code = 'UGA';
  SELECT org_id INTO l_org1 FROM organisations WHERE org_name = 'Demo Relief Network';
  SELECT org_id INTO l_org2 FROM organisations WHERE org_name = 'Demo Health Alliance';
  pkg_security.create_user('admin1',   'Demo System Administrator', 'ChangeMe#2026', 'SYS_ADMIN',       NULL,   NULL);
  pkg_security.create_user('org1',     'Demo Organisation Officer', 'ChangeMe#2026', 'ORG_OFFICER',     l_org1, l_rwa);
  pkg_security.create_user('medic1',   'Demo Medical Officer RW',   'ChangeMe#2026', 'MEDICAL_OFFICER', l_org1, l_rwa);
  pkg_security.create_user('medic2',   'Demo Medical Officer UG',   'ChangeMe#2026', 'MEDICAL_OFFICER', l_org2, l_uga);
  pkg_security.create_user('social1',  'Demo Social Worker RW',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org1, l_rwa);
  pkg_security.create_user('social2',  'Demo Social Worker UG',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org2, l_uga);
  pkg_security.create_user('coord1',   'Demo Regional Coordinator', 'ChangeMe#2026', 'REGIONAL_COORD',  NULL,   l_rwa);
  pkg_security.create_user('analyst1', 'Demo Data Analyst',         'ChangeMe#2026', 'DATA_ANALYST',    NULL,   NULL);
  pkg_security.create_user('inactive1','Demo Inactive Account',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org1, l_rwa);
  UPDATE users_account SET status = 'INACTIVE' WHERE username = 'inactive1';
  pkg_security.end_system_job;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Demo users created.');
END;
/


PROMPT ===== [23/23] security/02_object_grants.sql =====
-- Run as hca_owner AFTER all objects exist. One object per GRANT (Oracle syntax).
GRANT EXECUTE ON pkg_session TO hca_app;
GRANT EXECUTE ON pkg_assist TO hca_app;
GRANT EXECUTE ON pkg_reports TO hca_app;
GRANT EXECUTE ON sp_print_audit_trail TO hca_app;
GRANT EXECUTE ON sp_unmet_needs_report TO hca_app;
GRANT EXECUTE ON sp_mark_alerts_read TO hca_app;
GRANT SELECT ON v_med_health_needs TO hca_app;
GRANT SELECT ON v_med_referrals TO hca_app;
GRANT SELECT ON v_social_requests TO hca_app;
GRANT SELECT ON v_social_distributions TO hca_app;
GRANT SELECT ON v_regional_alerts TO hca_app;
GRANT SELECT ON v_audit_history TO hca_app;
GRANT SELECT ON v_an_population_by_country TO hca_app;
GRANT SELECT ON v_an_population_by_type TO hca_app;
GRANT SELECT ON v_an_requests_summary TO hca_app;
GRANT SELECT ON v_an_activities_summary TO hca_app;
GRANT SELECT ON v_an_unmet_by_region TO hca_app;
GRANT SELECT ON v_an_health_needs_summary TO hca_app;
GRANT SELECT ON v_an_location_needs TO hca_app;
GRANT SELECT ON v_an_origin_by_asylum TO hca_app;
-- Read-only AI account: approved de-identified views ONLY + session facade
GRANT EXECUTE ON pkg_session TO hca_ask_ro;
GRANT SELECT ON v_an_population_by_country TO hca_ask_ro;
GRANT SELECT ON v_an_population_by_type TO hca_ask_ro;
GRANT SELECT ON v_an_origin_by_asylum TO hca_ask_ro;
GRANT SELECT ON v_an_requests_summary TO hca_ask_ro;
GRANT SELECT ON v_an_activities_summary TO hca_ask_ro;
GRANT SELECT ON v_an_unmet_by_region TO hca_ask_ro;
GRANT SELECT ON v_an_health_needs_summary TO hca_ask_ro;
GRANT SELECT ON v_an_location_needs TO hca_ask_ro;


PROMPT ===== COMPILE CHECK (the two queries below must return NO ROWS) =====
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;
SELECT object_name, object_type, status FROM user_objects WHERE status <> 'VALID';
PROMPT ===== COUNTS (expected: 27 tables, 16 triggers) =====
SELECT (SELECT COUNT(*) FROM user_tables) AS tables_, (SELECT COUNT(*) FROM user_triggers) AS triggers_,
       (SELECT COUNT(*) FROM user_views) AS views_, (SELECT COUNT(*) FROM user_objects WHERE object_type='PACKAGE BODY') AS packages_ FROM dual;
PROMPT Setup finished.
