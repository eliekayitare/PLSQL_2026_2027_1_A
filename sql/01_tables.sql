/* =====================================================================
   01_tables.sql            RUN AS: remit_app
   Rwanda Cross-Border Remittance & FX Corridor Decision System
   Creates the 21 project tables with primary keys, foreign keys,
   CHECK / UNIQUE / NOT NULL constraints and indexes.

   Groups of tables
     Security     : roles, actions, role_permissions, app_users
     Reference    : countries, currencies, periods, providers, corridors
     Market data  : price_quotes, fx_reference_rates
     Rules        : rule_settings
     Transactions : remittance_requests, compliance_reviews, rate_alerts,
                    notifications
     Prediction   : forecasts
     Data loading : load_runs, rejected_rows, cleaning_log
                    (+ staging tables in 02_staging.sql)
     History      : audit_log
   Re-running this script DROPS and recreates everything.
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
SET SERVEROUTPUT ON

-- ---------- clean re-run: drop old objects if they exist ----------
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
             WHERE table_name IN (
              'AUDIT_LOG','CLEANING_LOG','REJECTED_ROWS','FORECASTS',
              'NOTIFICATIONS','RATE_ALERTS','COMPLIANCE_REVIEWS',
              'REMITTANCE_REQUESTS','RULE_SETTINGS','FX_REFERENCE_RATES',
              'PRICE_QUOTES','LOAD_RUNS','CORRIDORS','PROVIDERS','PERIODS',
              'CURRENCIES','COUNTRIES','APP_USERS','ROLE_PERMISSIONS',
              'ACTIONS','ROLES'))
  LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- =====================================================================
-- SECURITY
-- =====================================================================
CREATE TABLE roles (
  role_code    VARCHAR2(20)  CONSTRAINT pk_roles PRIMARY KEY,
  role_name    VARCHAR2(60)  NOT NULL,
  description  VARCHAR2(300)
);

-- Every user action has a code. The package checks the role against
-- role_permissions before doing anything.
CREATE TABLE actions (
  action_code  VARCHAR2(40)  CONSTRAINT pk_actions PRIMARY KEY,
  description  VARCHAR2(300) NOT NULL
);

CREATE TABLE role_permissions (
  role_code    VARCHAR2(20) NOT NULL CONSTRAINT fk_rp_role   REFERENCES roles(role_code),
  action_code  VARCHAR2(40) NOT NULL CONSTRAINT fk_rp_action REFERENCES actions(action_code),
  CONSTRAINT pk_role_permissions PRIMARY KEY (role_code, action_code)
);

CREATE TABLE app_users (
  user_id            NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
  username           VARCHAR2(40)  NOT NULL CONSTRAINT uq_users_username UNIQUE,
  full_name          VARCHAR2(100) NOT NULL,
  email              VARCHAR2(120) CONSTRAINT uq_users_email UNIQUE,
  role_code          VARCHAR2(20)  NOT NULL CONSTRAINT fk_users_role REFERENCES roles(role_code),
  status             VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL
                     CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','INACTIVE','SUSPENDED')),
  password_hash      VARCHAR2(64)  NOT NULL,
  created_at         TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  status_changed_at  TIMESTAMP,
  CONSTRAINT ck_users_email CHECK (email IS NULL OR email LIKE '%_@_%._%')
);

-- =====================================================================
-- REFERENCE DATA (filled by etl_pkg from the World Bank file)
-- =====================================================================
CREATE TABLE countries (
  country_code      CHAR(3)       CONSTRAINT pk_countries PRIMARY KEY,
  country_name      VARCHAR2(80)  NOT NULL,
  region            VARCHAR2(80),
  income_group      VARCHAR2(40),
  lending_category  VARCHAR2(20),
  CONSTRAINT ck_country_code CHECK (REGEXP_LIKE(country_code, '^[A-Z]{3}$'))
);

CREATE TABLE currencies (
  currency_code  CHAR(3)      CONSTRAINT pk_currencies PRIMARY KEY,
  currency_name  VARCHAR2(60) NOT NULL,
  CONSTRAINT ck_currency_code CHECK (REGEXP_LIKE(currency_code, '^[A-Z]{3}$'))
);

CREATE TABLE periods (
  period_code  VARCHAR2(7) CONSTRAINT pk_periods PRIMARY KEY,   -- e.g. 2024_3Q
  year_num     NUMBER(4)   NOT NULL,
  quarter_num  NUMBER(1)   NOT NULL CONSTRAINT ck_period_q CHECK (quarter_num BETWEEN 1 AND 4),
  period_index NUMBER      NOT NULL,                             -- year*4+quarter, for ordering/forecasting
  start_date   DATE        NOT NULL,
  CONSTRAINT ck_period_fmt CHECK (REGEXP_LIKE(period_code, '^[0-9]{4}_[1-4]Q$')),
  CONSTRAINT uq_period_index UNIQUE (period_index)
);

CREATE TABLE providers (
  provider_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_providers PRIMARY KEY,
  provider_name  VARCHAR2(120) NOT NULL CONSTRAINT uq_provider_name UNIQUE,
  firm_type      VARCHAR2(60),
  status         VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL
                 CONSTRAINT ck_provider_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

CREATE TABLE corridors (
  corridor_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_corridors PRIMARY KEY,
  corridor_code       VARCHAR2(6) NOT NULL CONSTRAINT uq_corridor_code UNIQUE,   -- e.g. GBRRWA
  source_country      CHAR(3) NOT NULL CONSTRAINT fk_corr_src  REFERENCES countries(country_code),
  dest_country        CHAR(3) NOT NULL CONSTRAINT fk_corr_dest REFERENCES countries(country_code),
  source_currency     CHAR(3) CONSTRAINT fk_corr_cur REFERENCES currencies(currency_code),
  status              VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL
                      CONSTRAINT ck_corr_status CHECK (status IN ('ACTIVE','SUSPENDED')),
  is_rwanda_corridor  CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_corr_rwa CHECK (is_rwanda_corridor IN ('Y','N')),
  is_east_africa      CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_corr_ea  CHECK (is_east_africa IN ('Y','N')),
  CONSTRAINT ck_corr_diff CHECK (source_country <> dest_country)
);

-- =====================================================================
-- MARKET DATA
-- =====================================================================
CREATE TABLE load_runs (
  load_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_runs PRIMARY KEY,
  started_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at    TIMESTAMP,
  run_by         NUMBER CONSTRAINT fk_load_user REFERENCES app_users(user_id),
  rows_read      NUMBER DEFAULT 0 NOT NULL,
  rows_loaded    NUMBER DEFAULT 0 NOT NULL,
  rows_rejected  NUMBER DEFAULT 0 NOT NULL,
  status         VARCHAR2(10) DEFAULT 'RUNNING' NOT NULL
                 CONSTRAINT ck_load_status CHECK (status IN ('RUNNING','DONE','FAILED'))
);

-- One row = one price observed by the World Bank for one provider,
-- one corridor, one quarter, for sending the equivalent of USD 200
-- (tier 1) and USD 500 (tier 2).
CREATE TABLE price_quotes (
  quote_id            NUMBER       CONSTRAINT pk_price_quotes PRIMARY KEY,   -- World Bank id
  period_code         VARCHAR2(7)  NOT NULL CONSTRAINT fk_q_period   REFERENCES periods(period_code),
  corridor_id         NUMBER       NOT NULL CONSTRAINT fk_q_corridor REFERENCES corridors(corridor_id),
  provider_id         NUMBER       NOT NULL CONSTRAINT fk_q_provider REFERENCES providers(provider_id),
  payment_instrument  VARCHAR2(100),
  access_point        VARCHAR2(100),
  pickup_method       VARCHAR2(60),
  channel             VARCHAR2(15) NOT NULL
                      CONSTRAINT ck_q_channel CHECK (channel IN ('CASH','BANK','MOBILE_MONEY','CARD','OTHER')),
  speed               VARCHAR2(30),
  lcu_code            CHAR(3)      NOT NULL CONSTRAINT fk_q_currency REFERENCES currencies(currency_code),
  amount1_lcu         NUMBER       NOT NULL CONSTRAINT ck_q_amt1 CHECK (amount1_lcu > 0),
  fee1_lcu            NUMBER       NOT NULL CONSTRAINT ck_q_fee1 CHECK (fee1_lcu >= 0),
  fx_rate1            NUMBER       NOT NULL CONSTRAINT ck_q_fx1  CHECK (fx_rate1 > 0),
  fx_margin1_pct      NUMBER(8,2)  NOT NULL,
  total_cost1_pct     NUMBER(8,2)  NOT NULL,
  amount2_lcu         NUMBER       CONSTRAINT ck_q_amt2 CHECK (amount2_lcu > 0),
  fee2_lcu            NUMBER       CONSTRAINT ck_q_fee2 CHECK (fee2_lcu >= 0),
  fx_margin2_pct      NUMBER(8,2),
  total_cost2_pct     NUMBER(8,2),
  interbank_fx        NUMBER       NOT NULL CONSTRAINT ck_q_ibfx CHECK (interbank_fx > 0),
  transparent         CHAR(1)      NOT NULL CONSTRAINT ck_q_transp CHECK (transparent IN ('Y','N')),
  network_coverage    VARCHAR2(10) CONSTRAINT ck_q_cov CHECK (network_coverage IN ('High','Medium','Low')),
  collected_on        DATE         NOT NULL,
  cost_flag           VARCHAR2(10) DEFAULT 'NORMAL' NOT NULL
                      CONSTRAINT ck_q_flag CHECK (cost_flag IN ('NORMAL','HIGH_COST','PROMO')),
  load_id             NUMBER       CONSTRAINT fk_q_load REFERENCES load_runs(load_id),
  last_modified_by    NUMBER       CONSTRAINT fk_q_moduser REFERENCES app_users(user_id),
  last_modified_at    TIMESTAMP
);
CREATE INDEX ix_q_corridor_period ON price_quotes (corridor_id, period_code);
CREATE INDEX ix_q_provider        ON price_quotes (provider_id);
CREATE INDEX ix_q_period          ON price_quotes (period_code);

-- How many RWF one unit of a currency was worth in a quarter
-- (median interbank rate of the X -> Rwanda corridors).
CREATE TABLE fx_reference_rates (
  currency_code  CHAR(3)     NOT NULL CONSTRAINT fk_fx_cur    REFERENCES currencies(currency_code),
  period_code    VARCHAR2(7) NOT NULL CONSTRAINT fk_fx_period REFERENCES periods(period_code),
  rwf_per_unit   NUMBER      NOT NULL CONSTRAINT ck_fx_rate CHECK (rwf_per_unit > 0),
  source_note    VARCHAR2(200),
  updated_by     NUMBER      CONSTRAINT fk_fx_user REFERENCES app_users(user_id),
  updated_at     TIMESTAMP,
  CONSTRAINT pk_fx_reference_rates PRIMARY KEY (currency_code, period_code)
);

-- =====================================================================
-- RULE SETTINGS (ceilings and thresholds the admin can change live)
-- =====================================================================
CREATE TABLE rule_settings (
  setting_key   VARCHAR2(40)  CONSTRAINT pk_rule_settings PRIMARY KEY,
  num_value     NUMBER        NOT NULL CONSTRAINT ck_rule_value CHECK (num_value >= 0),
  description   VARCHAR2(300) NOT NULL,
  updated_by    NUMBER        CONSTRAINT fk_rule_user REFERENCES app_users(user_id),
  updated_at    TIMESTAMP
);

-- =====================================================================
-- TRANSACTIONS
-- =====================================================================
CREATE TABLE remittance_requests (
  request_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_requests PRIMARY KEY,
  sender_id           NUMBER       NOT NULL CONSTRAINT fk_req_sender   REFERENCES app_users(user_id),
  corridor_id         NUMBER       NOT NULL CONSTRAINT fk_req_corridor REFERENCES corridors(corridor_id),
  quote_id            NUMBER       NOT NULL CONSTRAINT fk_req_quote    REFERENCES price_quotes(quote_id),
  amount_lcu          NUMBER       NOT NULL CONSTRAINT ck_req_amt CHECK (amount_lcu > 0),
  lcu_code            CHAR(3)      NOT NULL CONSTRAINT fk_req_cur REFERENCES currencies(currency_code),
  amount_rwf          NUMBER(14,2) NOT NULL CONSTRAINT ck_req_rwf CHECK (amount_rwf > 0),
  est_fee_lcu         NUMBER(14,2),
  est_total_cost_pct  NUMBER(8,2),
  needs_approval      CHAR(1)      DEFAULT 'N' NOT NULL CONSTRAINT ck_req_na CHECK (needs_approval IN ('Y','N')),
  status              VARCHAR2(20) NOT NULL
                      CONSTRAINT ck_req_status CHECK (status IN
                        ('SUBMITTED','PENDING_APPROVAL','APPROVED','REJECTED','CANCELLED')),
  created_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  updated_at          TIMESTAMP
);
CREATE INDEX ix_req_sender_date ON remittance_requests (sender_id, created_at);

CREATE TABLE compliance_reviews (
  review_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_reviews PRIMARY KEY,
  request_id   NUMBER       NOT NULL CONSTRAINT fk_rev_request REFERENCES remittance_requests(request_id),
  officer_id   NUMBER       NOT NULL CONSTRAINT fk_rev_officer REFERENCES app_users(user_id),
  decision     VARCHAR2(10) NOT NULL CONSTRAINT ck_rev_decision CHECK (decision IN ('APPROVED','REJECTED')),
  comments     VARCHAR2(400),
  decided_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_rev_request UNIQUE (request_id)            -- one final decision per request
);

CREATE TABLE rate_alerts (
  alert_id            NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_alerts PRIMARY KEY,
  user_id             NUMBER      NOT NULL CONSTRAINT fk_alert_user     REFERENCES app_users(user_id),
  corridor_id         NUMBER      NOT NULL CONSTRAINT fk_alert_corridor REFERENCES corridors(corridor_id),
  target_cost_pct     NUMBER(6,2) NOT NULL CONSTRAINT ck_alert_target CHECK (target_cost_pct > 0 AND target_cost_pct < 100),
  status              VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL
                      CONSTRAINT ck_alert_status CHECK (status IN ('ACTIVE','TRIGGERED','CANCELLED')),
  created_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  triggered_at        TIMESTAMP,
  triggered_quote_id  NUMBER CONSTRAINT fk_alert_quote REFERENCES price_quotes(quote_id)
);

CREATE TABLE notifications (
  notification_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_notifications PRIMARY KEY,
  user_id          NUMBER        NOT NULL CONSTRAINT fk_notif_user REFERENCES app_users(user_id),
  category         VARCHAR2(20)  NOT NULL
                   CONSTRAINT ck_notif_cat CHECK (category IN ('APPROVAL','DECISION','RATE_ALERT','FORECAST','HIGH_COST','INFO')),
  message          VARCHAR2(500) NOT NULL,
  is_read          CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_notif_read CHECK (is_read IN ('Y','N')),
  created_at       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_notif_user ON notifications (user_id, is_read);

-- =====================================================================
-- PREDICTION
-- =====================================================================
CREATE TABLE forecasts (
  forecast_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_forecasts PRIMARY KEY,
  corridor_id         NUMBER       NOT NULL CONSTRAINT fk_fc_corridor REFERENCES corridors(corridor_id),
  target_period       VARCHAR2(7)  NOT NULL CONSTRAINT ck_fc_period CHECK (REGEXP_LIKE(target_period, '^[0-9]{4}_[1-4]Q$')),
  method              VARCHAR2(12) NOT NULL CONSTRAINT ck_fc_method CHECK (method IN ('LINEAR','MOVING_AVG')),
  predicted_cost_pct  NUMBER(8,2)  NOT NULL,
  backtest_mae        NUMBER(8,3),
  last_actual_pct     NUMBER(8,2),
  is_best             CHAR(1) DEFAULT 'N' NOT NULL CONSTRAINT ck_fc_best CHECK (is_best IN ('Y','N')),
  created_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_fc UNIQUE (corridor_id, target_period, method)
);

-- =====================================================================
-- DATA LOADING REPORTS
-- =====================================================================
CREATE TABLE rejected_rows (
  reject_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected PRIMARY KEY,
  load_id       NUMBER        NOT NULL CONSTRAINT fk_rej_load REFERENCES load_runs(load_id),
  stg_row_id    NUMBER        NOT NULL,
  source_id     VARCHAR2(20),
  period_code   VARCHAR2(20),
  corridor_code VARCHAR2(20),
  firm          VARCHAR2(200),
  reason_code   VARCHAR2(20)  NOT NULL,
  reason_text   VARCHAR2(400) NOT NULL,
  rejected_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_rej_reason ON rejected_rows (load_id, reason_code);

-- Problems that were FIXED (row kept): what, how, how many rows.
CREATE TABLE cleaning_log (
  load_id      NUMBER        NOT NULL CONSTRAINT fk_clean_load REFERENCES load_runs(load_id),
  issue_code   VARCHAR2(20)  NOT NULL,
  issue        VARCHAR2(200) NOT NULL,
  action_taken VARCHAR2(300) NOT NULL,
  rows_affected NUMBER       NOT NULL,
  CONSTRAINT pk_cleaning_log PRIMARY KEY (load_id, issue_code)
);

-- =====================================================================
-- HISTORY (immutable - a trigger blocks UPDATE and DELETE)
-- =====================================================================
CREATE TABLE audit_log (
  audit_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit PRIMARY KEY,
  table_name       VARCHAR2(30)  NOT NULL,
  record_key       VARCHAR2(60)  NOT NULL,
  action           VARCHAR2(10)  NOT NULL CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE')),
  column_name      VARCHAR2(30),
  old_value        VARCHAR2(400),
  new_value        VARCHAR2(400),
  changed_by_id    NUMBER,
  changed_by_name  VARCHAR2(60)  NOT NULL,
  changed_at       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_audit_table ON audit_log (table_name, record_key);

PROMPT 01_tables.sql finished: 21 tables created.
