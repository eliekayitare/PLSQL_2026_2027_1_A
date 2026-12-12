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
