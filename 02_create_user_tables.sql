-- 02_create_user_tables.sql
-- Rwanda Export Diversification: the 9 tables for users, their actions, loading and history.
-- Run in the FINAL_PROJECT connection with F5 (Run Script), after 01_create_data_tables.sql.

------------------------------------------------------------
-- 1. ROLES: database manager, policymaker, local manufacturer
------------------------------------------------------------
CREATE TABLE roles (
  role_id      NUMBER(2)      CONSTRAINT pk_roles PRIMARY KEY,
  role_name    VARCHAR2(30)   CONSTRAINT nn_roles_name NOT NULL
                              CONSTRAINT uq_roles_name UNIQUE,
  description  VARCHAR2(200)
);

------------------------------------------------------------
-- 2. APP_USERS: people who use the system (no passwords; picked by username)
------------------------------------------------------------
CREATE TABLE app_users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY
              CONSTRAINT pk_app_users PRIMARY KEY,
  username    VARCHAR2(30)   CONSTRAINT nn_users_username NOT NULL
                             CONSTRAINT uq_users_username UNIQUE,
  full_name   VARCHAR2(100)  CONSTRAINT nn_users_full_name NOT NULL,
  role_id     NUMBER(2)      CONSTRAINT nn_users_role NOT NULL
                             CONSTRAINT fk_users_role REFERENCES roles (role_id),
  is_active   CHAR(1)        DEFAULT 'Y'
                             CONSTRAINT nn_users_active NOT NULL
                             CONSTRAINT ck_users_active CHECK (is_active IN ('Y', 'N')),
  created_at  DATE           DEFAULT SYSDATE
                             CONSTRAINT nn_users_created NOT NULL
);

------------------------------------------------------------
-- 3. ALERT_THRESHOLDS: set by policymakers (rule 4)
------------------------------------------------------------
CREATE TABLE alert_thresholds (
  threshold_id  NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_alert_thresholds PRIMARY KEY,
  user_id       NUMBER         CONSTRAINT nn_at_user NOT NULL
                               CONSTRAINT fk_at_user REFERENCES app_users (user_id),
  growth_pct    NUMBER(5,1)    CONSTRAINT nn_at_growth NOT NULL
                               CONSTRAINT ck_at_growth CHECK (growth_pct BETWEEN 5 AND 500),
  start_year    NUMBER(4)      CONSTRAINT nn_at_start NOT NULL
                               CONSTRAINT fk_at_start REFERENCES periods (period_year),
  end_year      NUMBER(4)      CONSTRAINT nn_at_end NOT NULL
                               CONSTRAINT fk_at_end REFERENCES periods (period_year),
  created_at    DATE           DEFAULT SYSDATE
                               CONSTRAINT nn_at_created NOT NULL,
  CONSTRAINT ck_at_years CHECK (start_year < end_year)
);

------------------------------------------------------------
-- 4. ALERTS: products flagged when a threshold is saved (created by a trigger)
--    If a policymaker removes a threshold, its alerts are removed with it.
------------------------------------------------------------
CREATE TABLE alerts (
  alert_id         NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_alerts PRIMARY KEY,
  threshold_id     NUMBER         CONSTRAINT nn_alerts_threshold NOT NULL
                                  CONSTRAINT fk_alerts_threshold REFERENCES alert_thresholds (threshold_id)
                                  ON DELETE CASCADE,
  hs_code          VARCHAR2(4)    CONSTRAINT nn_alerts_product NOT NULL
                                  CONSTRAINT fk_alerts_product REFERENCES products (hs_code),
  start_value_usd  NUMBER(18,2),
  end_value_usd    NUMBER(18,2),
  growth_pct       NUMBER(12,1),
  created_at       DATE           DEFAULT SYSDATE
                                  CONSTRAINT nn_alerts_created NOT NULL
);

------------------------------------------------------------
-- 5. PRIORITY_PRODUCTS: products marked by policymakers, with a decision note
------------------------------------------------------------
CREATE TABLE priority_products (
  priority_id    NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_priority_products PRIMARY KEY,
  hs_code        VARCHAR2(4)    CONSTRAINT nn_pp_product NOT NULL
                                CONSTRAINT fk_pp_product REFERENCES products (hs_code),
  user_id        NUMBER         CONSTRAINT nn_pp_user NOT NULL
                                CONSTRAINT fk_pp_user REFERENCES app_users (user_id),
  decision_note  VARCHAR2(500)  CONSTRAINT nn_pp_note NOT NULL,
  marked_at      DATE           DEFAULT SYSDATE
                                CONSTRAINT nn_pp_marked NOT NULL
);

------------------------------------------------------------
-- 6. WATCHLIST: products each manufacturer follows
------------------------------------------------------------
CREATE TABLE watchlist (
  watch_id  NUMBER GENERATED ALWAYS AS IDENTITY
            CONSTRAINT pk_watchlist PRIMARY KEY,
  user_id   NUMBER       CONSTRAINT nn_wl_user NOT NULL
                         CONSTRAINT fk_wl_user REFERENCES app_users (user_id),
  hs_code   VARCHAR2(4)  CONSTRAINT nn_wl_product NOT NULL
                         CONSTRAINT fk_wl_product REFERENCES products (hs_code),
  added_at  DATE         DEFAULT SYSDATE
                         CONSTRAINT nn_wl_added NOT NULL
);

------------------------------------------------------------
-- 7. LOAD_BATCHES: one row per data load (the load report)
------------------------------------------------------------
CREATE TABLE load_batches (
  batch_id       NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_load_batches PRIMARY KEY,
  source_file    VARCHAR2(200)  CONSTRAINT nn_lb_file NOT NULL,
  loaded_by      NUMBER         CONSTRAINT nn_lb_user NOT NULL
                                CONSTRAINT fk_lb_user REFERENCES app_users (user_id),
  started_at     DATE           DEFAULT SYSDATE
                                CONSTRAINT nn_lb_started NOT NULL,
  finished_at    DATE,
  rows_read      NUMBER         DEFAULT 0 CONSTRAINT ck_lb_read     CHECK (rows_read >= 0),
  rows_loaded    NUMBER         DEFAULT 0 CONSTRAINT ck_lb_loaded   CHECK (rows_loaded >= 0),
  rows_rejected  NUMBER         DEFAULT 0 CONSTRAINT ck_lb_rejected CHECK (rows_rejected >= 0),
  status         VARCHAR2(20)   DEFAULT 'RUNNING'
                                CONSTRAINT nn_lb_status NOT NULL
                                CONSTRAINT ck_lb_status CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED'))
);

------------------------------------------------------------
-- 8. REJECTED_ROWS: every bad CSV row, kept with its reason
--    Raw values are stored as text, exactly as they came in
------------------------------------------------------------
CREATE TABLE rejected_rows (
  reject_id    NUMBER GENERATED ALWAYS AS IDENTITY
               CONSTRAINT pk_rejected_rows PRIMARY KEY,
  batch_id     NUMBER          CONSTRAINT nn_rr_batch NOT NULL
                               CONSTRAINT fk_rr_batch REFERENCES load_batches (batch_id),
  raw_year     VARCHAR2(20),
  raw_flow     VARCHAR2(20),
  raw_partner  VARCHAR2(100),
  raw_product  VARCHAR2(20),
  raw_value    VARCHAR2(50),
  reason       VARCHAR2(400)   CONSTRAINT nn_rr_reason NOT NULL,
  rejected_at  DATE            DEFAULT SYSDATE
                               CONSTRAINT nn_rr_rejected NOT NULL
);

------------------------------------------------------------
-- 9. CHANGE_HISTORY: who changed what, and when
------------------------------------------------------------
CREATE TABLE change_history (
  history_id  NUMBER GENERATED ALWAYS AS IDENTITY
              CONSTRAINT pk_change_history PRIMARY KEY,
  user_id     NUMBER          CONSTRAINT fk_ch_user REFERENCES app_users (user_id),
  table_name  VARCHAR2(30)    CONSTRAINT nn_ch_table NOT NULL,
  action      VARCHAR2(10)    CONSTRAINT nn_ch_action NOT NULL
                              CONSTRAINT ck_ch_action CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
  record_key  VARCHAR2(100),
  old_value   VARCHAR2(4000),
  new_value   VARCHAR2(4000),
  changed_at  TIMESTAMP       DEFAULT SYSTIMESTAMP
                              CONSTRAINT nn_ch_changed NOT NULL
);
