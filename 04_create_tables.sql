-- 04_create_tables.sql 

-- ===== Users and access =====
CREATE TABLE roles (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  role_name  VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_roles PRIMARY KEY (role_id),
  CONSTRAINT uq_roles_name UNIQUE (role_name)
);

CREATE TABLE app_users (
  user_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  username   VARCHAR2(50) NOT NULL,
  full_name  VARCHAR2(100),
  role_id    NUMBER NOT NULL,
  is_active  CHAR(1) DEFAULT 'Y' NOT NULL,
  created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_app_users PRIMARY KEY (user_id),
  CONSTRAINT uq_app_users_username UNIQUE (username),
  CONSTRAINT fk_app_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
  CONSTRAINT ck_app_users_active CHECK (is_active IN ('Y','N'))
);

-- ===== Parks and states =====
CREATE TABLE states (
  state_code VARCHAR2(5) NOT NULL,
  state_name VARCHAR2(60),
  CONSTRAINT pk_states PRIMARY KEY (state_code)
);

CREATE TABLE parks_sites (
  park_code  VARCHAR2(10) NOT NULL,
  park_name  VARCHAR2(150),
  CONSTRAINT pk_parks_sites PRIMARY KEY (park_code)
);

CREATE TABLE park_states (
  park_code  VARCHAR2(10) NOT NULL,
  state_code VARCHAR2(5)  NOT NULL,
  CONSTRAINT pk_park_states PRIMARY KEY (park_code, state_code),
  CONSTRAINT fk_ps_park  FOREIGN KEY (park_code)  REFERENCES parks_sites (park_code),
  CONSTRAINT fk_ps_state FOREIGN KEY (state_code) REFERENCES states (state_code)
);

-- ===== Visits and analysis =====
CREATE TABLE visitation_stats (
  stat_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  park_code  VARCHAR2(10) NOT NULL,
  stat_year  NUMBER(4)    NOT NULL,
  stat_month NUMBER(2)    NOT NULL,
  visits     NUMBER(12)   NOT NULL,
  zero_flag  CHAR(1) DEFAULT 'N' NOT NULL,
  CONSTRAINT pk_visitation_stats PRIMARY KEY (stat_id),
  CONSTRAINT uq_visitation_period UNIQUE (park_code, stat_year, stat_month),
  CONSTRAINT fk_vs_park FOREIGN KEY (park_code) REFERENCES parks_sites (park_code),
  CONSTRAINT ck_vs_year  CHECK (stat_year BETWEEN 1979 AND 2025),
  CONSTRAINT ck_vs_month CHECK (stat_month BETWEEN 1 AND 12),
  CONSTRAINT ck_vs_visits CHECK (visits >= 0),
  CONSTRAINT ck_vs_zero CHECK (zero_flag IN ('Y','N'))
);

CREATE TABLE season_classification (
  park_code  VARCHAR2(10) NOT NULL,
  stat_month NUMBER(2)    NOT NULL,
  avg_visits NUMBER(14,2),
  season     VARCHAR2(10) NOT NULL,
  computed_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_season_class PRIMARY KEY (park_code, stat_month),
  CONSTRAINT fk_sc_park FOREIGN KEY (park_code) REFERENCES parks_sites (park_code),
  CONSTRAINT ck_sc_month  CHECK (stat_month BETWEEN 1 AND 12),
  CONSTRAINT ck_sc_season CHECK (season IN ('PEAK','SHOULDER','LOW'))
);

-- ===== Overcrowding =====
CREATE TABLE capacity_thresholds (
  park_code     VARCHAR2(10) NOT NULL,
  monthly_limit NUMBER(12)   NOT NULL,
  updated_by    NUMBER,
  updated_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_cap_thresholds PRIMARY KEY (park_code),
  CONSTRAINT fk_ct_park FOREIGN KEY (park_code) REFERENCES parks_sites (park_code),
  CONSTRAINT fk_ct_user FOREIGN KEY (updated_by) REFERENCES app_users (user_id),
  CONSTRAINT ck_ct_limit CHECK (monthly_limit > 0)
);

CREATE TABLE capacity_alerts (
  alert_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  park_code     VARCHAR2(10) NOT NULL,
  stat_year     NUMBER(4)    NOT NULL,
  stat_month    NUMBER(2)    NOT NULL,
  visits        NUMBER(12)   NOT NULL,
  monthly_limit NUMBER(12)   NOT NULL,
  alert_status  VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  created_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_capacity_alerts PRIMARY KEY (alert_id),
  CONSTRAINT uq_alert_period UNIQUE (park_code, stat_year, stat_month),
  CONSTRAINT fk_ca_park FOREIGN KEY (park_code) REFERENCES parks_sites (park_code),
  CONSTRAINT ck_ca_status CHECK (alert_status IN ('OPEN','REVIEWED','CLOSED'))
);

-- ===== Data loading and history =====
CREATE TABLE data_load_runs (
  load_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  run_by        VARCHAR2(50) DEFAULT USER NOT NULL,
  started_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at   TIMESTAMP,
  rows_read     NUMBER,
  rows_loaded   NUMBER,
  rows_rejected NUMBER,
  CONSTRAINT pk_data_load_runs PRIMARY KEY (load_id)
);

CREATE TABLE rejected_rows (
  reject_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  load_id     NUMBER,
  unit_code   VARCHAR2(20),
  year_txt    VARCHAR2(20),
  month_txt   VARCHAR2(20),
  statistic   VARCHAR2(20),
  value_txt   VARCHAR2(100),
  reason      VARCHAR2(200) NOT NULL,
  rejected_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_rejected_rows PRIMARY KEY (reject_id),
  CONSTRAINT fk_rr_load FOREIGN KEY (load_id) REFERENCES data_load_runs (load_id)
);

CREATE TABLE audit_log (
  audit_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  table_name VARCHAR2(50)  NOT NULL,
  action     VARCHAR2(10)  NOT NULL,
  record_key VARCHAR2(100),
  old_value  VARCHAR2(400),
  new_value  VARCHAR2(400),
  changed_by VARCHAR2(50) DEFAULT USER NOT NULL,
  changed_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit_log PRIMARY KEY (audit_id),
  CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE'))
);