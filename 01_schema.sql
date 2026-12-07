-- ===========================================================
-- Rwanda Food Affordability Monitor : 01_schema.sql
-- Part 1: reference data, users, prices, baskets, results, audit
-- (Staging external table and rejected_row load come in 02_staging.sql)
-- ===========================================================

-- ---------- 1. Geography ----------
CREATE TABLE region (
  region_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_name  VARCHAR2(60) NOT NULL,
  CONSTRAINT uq_region_name UNIQUE (region_name)
);

CREATE TABLE district (
  district_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_id      NUMBER NOT NULL,
  district_name  VARCHAR2(80) NOT NULL,
  CONSTRAINT fk_district_region FOREIGN KEY (region_id) REFERENCES region(region_id),
  CONSTRAINT uq_district UNIQUE (region_id, district_name)
);

CREATE TABLE market (
  market_id    NUMBER PRIMARY KEY,               -- WFP market_id kept as is
  district_id  NUMBER NOT NULL,
  market_name  VARCHAR2(100) NOT NULL,
  latitude     NUMBER(9,5),
  longitude    NUMBER(9,5),
  CONSTRAINT fk_market_district FOREIGN KEY (district_id) REFERENCES district(district_id),
  CONSTRAINT ck_market_lat CHECK (latitude  BETWEEN -90  AND 90),
  CONSTRAINT ck_market_lon CHECK (longitude BETWEEN -180 AND 180)
);

-- ---------- 2. Products and units ----------
CREATE TABLE food_category (
  category_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_name  VARCHAR2(60) NOT NULL,
  CONSTRAINT uq_category_name UNIQUE (category_name)
);

CREATE TABLE commodity (
  commodity_id    NUMBER PRIMARY KEY,            -- WFP commodity_id kept as is
  category_id     NUMBER NOT NULL,
  commodity_name  VARCHAR2(100) NOT NULL,
  CONSTRAINT fk_commodity_category FOREIGN KEY (category_id) REFERENCES food_category(category_id),
  CONSTRAINT uq_commodity_name UNIQUE (commodity_name)
);

CREATE TABLE unit_of_measure (
  unit_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  unit_code      VARCHAR2(10) NOT NULL,          -- KG, L, Unit, Sack
  base_unit      VARCHAR2(10) NOT NULL,          -- unit used for basket maths
  to_base_factor NUMBER(12,4) NOT NULL,          -- multiply price by this to get price per base unit
  usable_in_basket CHAR(1) DEFAULT 'N' NOT NULL,
  CONSTRAINT uq_unit_code UNIQUE (unit_code),
  CONSTRAINT ck_unit_factor CHECK (to_base_factor > 0),
  CONSTRAINT ck_unit_basket CHECK (usable_in_basket IN ('Y','N'))
);

-- ---------- 3. Users, roles, access ----------
CREATE TABLE app_role (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  role_name  VARCHAR2(30) NOT NULL,
  CONSTRAINT uq_role_name UNIQUE (role_name),
  CONSTRAINT ck_role_name CHECK (role_name IN ('ADMIN','ANALYST','MARKET_OFFICER','CITIZEN'))
);

CREATE TABLE app_user (
  user_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username       VARCHAR2(40)  NOT NULL,
  full_name      VARCHAR2(100) NOT NULL,
  password_hash  VARCHAR2(128) NOT NULL,
  role_id        NUMBER NOT NULL,
  status         VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  created_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_username UNIQUE (username),
  CONSTRAINT fk_user_role FOREIGN KEY (role_id) REFERENCES app_role(role_id),
  CONSTRAINT ck_user_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

CREATE TABLE officer_market (                    -- which markets an officer may edit
  user_id    NUMBER NOT NULL,
  market_id  NUMBER NOT NULL,
  CONSTRAINT pk_officer_market PRIMARY KEY (user_id, market_id),
  CONSTRAINT fk_om_user   FOREIGN KEY (user_id)   REFERENCES app_user(user_id),
  CONSTRAINT fk_om_market FOREIGN KEY (market_id) REFERENCES market(market_id)
);

-- ---------- 4. Clean prices ----------
CREATE TABLE price_record (
  price_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  market_id       NUMBER NOT NULL,
  commodity_id    NUMBER NOT NULL,
  unit_id         NUMBER NOT NULL,
  price_date      DATE   NOT NULL,
  price_type      VARCHAR2(10) NOT NULL,         -- Retail / Wholesale
  price_flag      VARCHAR2(20) NOT NULL,         -- actual / aggregate / actual,aggregate
  price_rwf       NUMBER(12,2) NOT NULL,
  price_usd       NUMBER(10,2),
  norm_price_rwf  NUMBER(14,4),                  -- filled by trigger: price per base unit
  review_status   VARCHAR2(15) DEFAULT 'VALID' NOT NULL,
  entered_by      NUMBER,                        -- NULL = bulk load
  created_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT fk_price_market    FOREIGN KEY (market_id)    REFERENCES market(market_id),
  CONSTRAINT fk_price_commodity FOREIGN KEY (commodity_id) REFERENCES commodity(commodity_id),
  CONSTRAINT fk_price_unit      FOREIGN KEY (unit_id)      REFERENCES unit_of_measure(unit_id),
  CONSTRAINT fk_price_user      FOREIGN KEY (entered_by)   REFERENCES app_user(user_id),
  CONSTRAINT ck_price_positive  CHECK (price_rwf > 0),
  CONSTRAINT ck_price_type      CHECK (price_type IN ('Retail','Wholesale')),
  CONSTRAINT ck_price_review    CHECK (review_status IN ('VALID','PENDING_REVIEW','REJECTED')),
  CONSTRAINT uq_price_natural   UNIQUE (market_id, commodity_id, unit_id, price_date, price_type)
);
CREATE INDEX ix_price_mkt_date ON price_record (market_id, price_date);
CREATE INDEX ix_price_com_date ON price_record (commodity_id, price_date);

CREATE TABLE price_correction (
  correction_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  price_id       NUMBER NOT NULL,
  old_price_rwf  NUMBER(12,2) NOT NULL,
  new_price_rwf  NUMBER(12,2) NOT NULL,
  reason         VARCHAR2(400) NOT NULL,
  requested_by   NUMBER NOT NULL,
  requested_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  decision       VARCHAR2(10) DEFAULT 'PENDING' NOT NULL,
  decided_by     NUMBER,
  decided_at     TIMESTAMP,
  CONSTRAINT fk_corr_price FOREIGN KEY (price_id)     REFERENCES price_record(price_id),
  CONSTRAINT fk_corr_req   FOREIGN KEY (requested_by) REFERENCES app_user(user_id),
  CONSTRAINT fk_corr_dec   FOREIGN KEY (decided_by)   REFERENCES app_user(user_id),
  CONSTRAINT ck_corr_new   CHECK (new_price_rwf > 0),
  CONSTRAINT ck_corr_dec   CHECK (decision IN ('PENDING','APPROVED','REJECTED')),
  CONSTRAINT ck_corr_reason CHECK (LENGTH(TRIM(reason)) >= 5)
);

-- ---------- 5. Basket, income, thresholds ----------
CREATE TABLE basket (
  basket_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  basket_name  VARCHAR2(80) NOT NULL,
  basis_note   VARCHAR2(400),                    -- source of the quantities
  is_active    CHAR(1) DEFAULT 'N' NOT NULL,
  created_by   NUMBER NOT NULL,
  created_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_basket_name UNIQUE (basket_name),
  CONSTRAINT fk_basket_user FOREIGN KEY (created_by) REFERENCES app_user(user_id),
  CONSTRAINT ck_basket_active CHECK (is_active IN ('Y','N'))
);

CREATE TABLE basket_item (
  basket_id     NUMBER NOT NULL,
  commodity_id  NUMBER NOT NULL,
  qty_per_month NUMBER(8,2) NOT NULL,            -- in the commodity's base unit (kg or litre)
  CONSTRAINT pk_basket_item PRIMARY KEY (basket_id, commodity_id),
  CONSTRAINT fk_bi_basket    FOREIGN KEY (basket_id)    REFERENCES basket(basket_id),
  CONSTRAINT fk_bi_commodity FOREIGN KEY (commodity_id) REFERENCES commodity(commodity_id),
  CONSTRAINT ck_bi_qty CHECK (qty_per_month > 0)
);

CREATE TABLE income_reference (
  income_ref_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_id           NUMBER,                    -- NULL = national figure
  ref_year            NUMBER(4) NOT NULL,
  monthly_income_rwf  NUMBER(12,2) NOT NULL,
  source_name         VARCHAR2(200) NOT NULL,
  source_url          VARCHAR2(400) NOT NULL,
  CONSTRAINT fk_income_region FOREIGN KEY (region_id) REFERENCES region(region_id),
  CONSTRAINT ck_income_pos CHECK (monthly_income_rwf > 0),
  CONSTRAINT uq_income UNIQUE (region_id, ref_year)
);

CREATE TABLE affordability_level (
  level_code   VARCHAR2(15) PRIMARY KEY,         -- AFFORDABLE / STRAINED / UNAFFORDABLE
  min_pct      NUMBER(5,2) NOT NULL,
  max_pct      NUMBER(5,2) NOT NULL,
  CONSTRAINT ck_level_range CHECK (min_pct >= 0 AND max_pct > min_pct)
);

CREATE TABLE system_setting (
  setting_key    VARCHAR2(40) PRIMARY KEY,       -- e.g. ALERT_JUMP_PCT, OUTLIER_FACTOR
  setting_value  NUMBER NOT NULL,
  description    VARCHAR2(200)
);

-- ---------- 6. Results, alerts, forecasts ----------
CREATE TABLE basket_cost_monthly (
  cost_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  market_id      NUMBER NOT NULL,
  basket_id      NUMBER NOT NULL,
  month_start    DATE   NOT NULL,
  basket_cost    NUMBER(14,2) NOT NULL,
  items_priced   NUMBER(3) NOT NULL,             -- how many basket items had a price
  income_rwf     NUMBER(12,2),
  afford_pct     NUMBER(7,2),                    -- basket_cost / income * 100
  level_code     VARCHAR2(15),
  CONSTRAINT fk_bcm_market FOREIGN KEY (market_id) REFERENCES market(market_id),
  CONSTRAINT fk_bcm_basket FOREIGN KEY (basket_id) REFERENCES basket(basket_id),
  CONSTRAINT fk_bcm_level  FOREIGN KEY (level_code) REFERENCES affordability_level(level_code),
  CONSTRAINT uq_bcm UNIQUE (market_id, basket_id, month_start)
);

CREATE TABLE app_alert (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  market_id    NUMBER NOT NULL,
  month_start  DATE   NOT NULL,
  alert_type   VARCHAR2(20) NOT NULL,            -- COST_JUMP / FORECAST_RISK / OUTLIER
  message      VARCHAR2(400) NOT NULL,
  status       VARCHAR2(15) DEFAULT 'OPEN' NOT NULL,
  created_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  closed_by    NUMBER,
  CONSTRAINT fk_alert_market FOREIGN KEY (market_id) REFERENCES market(market_id),
  CONSTRAINT fk_alert_user   FOREIGN KEY (closed_by) REFERENCES app_user(user_id),
  CONSTRAINT ck_alert_type   CHECK (alert_type IN ('COST_JUMP','FORECAST_RISK','OUTLIER')),
  CONSTRAINT ck_alert_status CHECK (status IN ('OPEN','CLOSED'))
);

CREATE TABLE forecast (
  forecast_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  market_id       NUMBER NOT NULL,
  basket_id       NUMBER NOT NULL,
  target_month    DATE   NOT NULL,
  method_name     VARCHAR2(30) NOT NULL,         -- MOVING_AVG / REGRESSION
  predicted_cost  NUMBER(14,2) NOT NULL,
  test_error_mae  NUMBER(14,2),                  -- error measured on held-out months
  is_selected     CHAR(1) DEFAULT 'N' NOT NULL,  -- the better method
  created_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT fk_fc_market FOREIGN KEY (market_id) REFERENCES market(market_id),
  CONSTRAINT fk_fc_basket FOREIGN KEY (basket_id) REFERENCES basket(basket_id),
  CONSTRAINT ck_fc_sel CHECK (is_selected IN ('Y','N')),
  CONSTRAINT uq_fc UNIQUE (market_id, basket_id, target_month, method_name)
);

CREATE TABLE rainfall_monthly (
  district_id  NUMBER NOT NULL,
  month_start  DATE   NOT NULL,
  rain_mm      NUMBER(8,2) NOT NULL,
  CONSTRAINT pk_rain PRIMARY KEY (district_id, month_start),
  CONSTRAINT fk_rain_district FOREIGN KEY (district_id) REFERENCES district(district_id),
  CONSTRAINT ck_rain CHECK (rain_mm >= 0)
);

-- ---------- 7. Data loading and history ----------
CREATE TABLE load_run (
  load_id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  started_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at    TIMESTAMP,
  rows_read      NUMBER DEFAULT 0 NOT NULL,
  rows_loaded    NUMBER DEFAULT 0 NOT NULL,
  rows_rejected  NUMBER DEFAULT 0 NOT NULL,
  rows_flagged   NUMBER DEFAULT 0 NOT NULL
);

CREATE TABLE rejected_row (
  reject_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  load_id       NUMBER NOT NULL,
  raw_data      VARCHAR2(1000),                  -- the original CSV values
  reason_code   VARCHAR2(30) NOT NULL,
  reason_text   VARCHAR2(300) NOT NULL,
  CONSTRAINT fk_rej_load FOREIGN KEY (load_id) REFERENCES load_run(load_id)
);

CREATE TABLE audit_log (
  audit_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name   VARCHAR2(40) NOT NULL,
  record_key   VARCHAR2(60) NOT NULL,
  action_type  VARCHAR2(10) NOT NULL,            -- INSERT / UPDATE / DELETE / DECISION
  old_value    VARCHAR2(1000),
  new_value    VARCHAR2(1000),
  done_by      VARCHAR2(60) NOT NULL,            -- app username, or DB user if direct
  done_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_audit_action CHECK (action_type IN ('INSERT','UPDATE','DELETE','DECISION'))
);
CREATE INDEX ix_audit_table ON audit_log (table_name, done_at);

-- ---------- 8. Seed values that never come from the CSV ----------
INSERT INTO app_role (role_name) VALUES ('ADMIN');
INSERT INTO app_role (role_name) VALUES ('ANALYST');
INSERT INTO app_role (role_name) VALUES ('MARKET_OFFICER');
INSERT INTO app_role (role_name) VALUES ('CITIZEN');

INSERT INTO unit_of_measure (unit_code, base_unit, to_base_factor, usable_in_basket) VALUES ('KG',   'KG',   1, 'Y');
INSERT INTO unit_of_measure (unit_code, base_unit, to_base_factor, usable_in_basket) VALUES ('L',    'L',    1, 'Y');
INSERT INTO unit_of_measure (unit_code, base_unit, to_base_factor, usable_in_basket) VALUES ('Unit', 'Unit', 1, 'N');
INSERT INTO unit_of_measure (unit_code, base_unit, to_base_factor, usable_in_basket) VALUES ('Sack', 'Sack', 1, 'N');

-- Thresholds are PLACEHOLDERS: replace with a cited source before the demo.
INSERT INTO affordability_level VALUES ('AFFORDABLE',   0,  40);
INSERT INTO affordability_level VALUES ('STRAINED',    40,  60);
INSERT INTO affordability_level VALUES ('UNAFFORDABLE',60, 999);

INSERT INTO system_setting VALUES ('ALERT_JUMP_PCT',  15, 'Month on month basket cost rise that raises an alert');
INSERT INTO system_setting VALUES ('OUTLIER_FACTOR',   3, 'Price above factor x median, or below median / factor, is flagged');
COMMIT;

SELECT COUNT(*) FROM user_tables;
SELECT * FROM app_role;
SELECT * FROM affordability_level;
