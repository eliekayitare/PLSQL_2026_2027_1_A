-- 01_create_data_tables.sql
-- Rwanda Export Diversification: the 10 data tables.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
-- Tables are created in order, so every foreign key points to a table that already exists.

------------------------------------------------------------
-- 1. CONTINENTS: the 6 continents (typed in by hand later)
------------------------------------------------------------
CREATE TABLE continents (
  continent_id    NUMBER(2)     CONSTRAINT pk_continents PRIMARY KEY,
  continent_name  VARCHAR2(30)  CONSTRAINT nn_continents_name NOT NULL
                                CONSTRAINT uq_continents_name UNIQUE
);

------------------------------------------------------------
-- 2. COUNTRIES: trading partners (from partnerCode, partnerISO, partnerDesc)
--    continent_id is filled after loading, so it may be empty at first
------------------------------------------------------------
CREATE TABLE countries (
  country_code  NUMBER(4)      CONSTRAINT pk_countries PRIMARY KEY,
  iso3          VARCHAR2(3)    CONSTRAINT nn_countries_iso3 NOT NULL
                               CONSTRAINT uq_countries_iso3 UNIQUE,
  country_name  VARCHAR2(100)  CONSTRAINT nn_countries_name NOT NULL,
  continent_id  NUMBER(2)      CONSTRAINT fk_countries_continent
                               REFERENCES continents (continent_id)
);

------------------------------------------------------------
-- 3. PERIODS: years (from refYear, refPeriodId)
--    is_actual = 'Y' for years in the data, 'N' for future years used by the prediction
------------------------------------------------------------
CREATE TABLE periods (
  period_year    NUMBER(4)  CONSTRAINT pk_periods PRIMARY KEY,
  ref_period_id  NUMBER(8)  CONSTRAINT uq_periods_ref UNIQUE,
  is_actual      CHAR(1)    DEFAULT 'Y'
                            CONSTRAINT nn_periods_actual NOT NULL
                            CONSTRAINT ck_periods_actual CHECK (is_actual IN ('Y', 'N'))
);

------------------------------------------------------------
-- 4. FLOW_TYPES: export, import, re-export (from flowCode, flowDesc)
------------------------------------------------------------
CREATE TABLE flow_types (
  flow_code  VARCHAR2(2)   CONSTRAINT pk_flow_types PRIMARY KEY,
  flow_name  VARCHAR2(20)  CONSTRAINT nn_flow_types_name NOT NULL
);

------------------------------------------------------------
-- 5. CLASSIFICATIONS: HS versions H4, H5, H6 (from classificationCode, classificationSearchCode)
------------------------------------------------------------
CREATE TABLE classifications (
  classification_code  VARCHAR2(2)   CONSTRAINT pk_classifications PRIMARY KEY,
  system_name          VARCHAR2(10)  CONSTRAINT nn_classifications_system NOT NULL
);

------------------------------------------------------------
-- 6. PRODUCTS: HS 4-digit product codes (from cmdCode, aggrLevel)
------------------------------------------------------------
CREATE TABLE products (
  hs_code   VARCHAR2(4)  CONSTRAINT pk_products PRIMARY KEY
                         CONSTRAINT ck_products_code CHECK (REGEXP_LIKE(hs_code, '^[0-9]{4}$')),
  hs_level  NUMBER(1)    CONSTRAINT nn_products_level NOT NULL
);

------------------------------------------------------------
-- 7. PRODUCT_DESCRIPTIONS: product name per HS version (from cmdCode, classificationCode, cmdDesc)
------------------------------------------------------------
CREATE TABLE product_descriptions (
  hs_code              VARCHAR2(4)    CONSTRAINT fk_pd_product
                                      REFERENCES products (hs_code),
  classification_code  VARCHAR2(2)    CONSTRAINT fk_pd_classification
                                      REFERENCES classifications (classification_code),
  description          VARCHAR2(500)  CONSTRAINT nn_pd_description NOT NULL,
  CONSTRAINT pk_product_descriptions PRIMARY KEY (hs_code, classification_code)
);

------------------------------------------------------------
-- 8. QUANTITY_UNITS: units of measure (from qtyUnitCode/Abbr and altQtyUnitCode/Abbr)
------------------------------------------------------------
CREATE TABLE quantity_units (
  unit_code  NUMBER(3)     CONSTRAINT pk_quantity_units PRIMARY KEY,
  unit_abbr  VARCHAR2(20)  CONSTRAINT nn_qu_abbr NOT NULL
                           CONSTRAINT uq_qu_abbr UNIQUE
);

------------------------------------------------------------
-- 9. TRADE_RECORDS: one row per year, flow, partner and product
------------------------------------------------------------
CREATE TABLE trade_records (
  record_id            NUMBER GENERATED ALWAYS AS IDENTITY
                       CONSTRAINT pk_trade_records PRIMARY KEY,
  period_year          NUMBER(4)     CONSTRAINT nn_tr_year NOT NULL
                                     CONSTRAINT fk_tr_period REFERENCES periods (period_year),
  flow_code            VARCHAR2(2)   CONSTRAINT nn_tr_flow NOT NULL
                                     CONSTRAINT fk_tr_flow REFERENCES flow_types (flow_code),
  partner_code         NUMBER(4)     CONSTRAINT nn_tr_partner NOT NULL
                                     CONSTRAINT fk_tr_partner REFERENCES countries (country_code),
  hs_code              VARCHAR2(4)   CONSTRAINT nn_tr_hs NOT NULL,
  classification_code  VARCHAR2(2)   CONSTRAINT nn_tr_class NOT NULL,
  qty_unit_code        NUMBER(3)     CONSTRAINT fk_tr_qty_unit REFERENCES quantity_units (unit_code),
  quantity             NUMBER        CONSTRAINT ck_tr_quantity CHECK (quantity >= 0),
  qty_estimated        CHAR(1)       DEFAULT 'N'
                                     CONSTRAINT nn_tr_qty_est NOT NULL
                                     CONSTRAINT ck_tr_qty_est CHECK (qty_estimated IN ('Y', 'N')),
  alt_qty_unit_code    NUMBER(3)     CONSTRAINT fk_tr_alt_unit REFERENCES quantity_units (unit_code),
  alt_quantity         NUMBER        CONSTRAINT ck_tr_alt_qty CHECK (alt_quantity >= 0),
  net_weight_kg        NUMBER        CONSTRAINT ck_tr_weight CHECK (net_weight_kg >= 0),
  weight_estimated     CHAR(1)       DEFAULT 'N'
                                     CONSTRAINT nn_tr_wgt_est NOT NULL
                                     CONSTRAINT ck_tr_wgt_est CHECK (weight_estimated IN ('Y', 'N')),
  cif_value_usd        NUMBER(18,2)  CONSTRAINT ck_tr_cif CHECK (cif_value_usd >= 0),
  fob_value_usd        NUMBER(18,2)  CONSTRAINT ck_tr_fob CHECK (fob_value_usd >= 0),
  trade_value_usd      NUMBER(18,2)  CONSTRAINT nn_tr_value NOT NULL
                                     CONSTRAINT ck_tr_value CHECK (trade_value_usd >= 0),
  -- the product code and HS version together must have a name
  CONSTRAINT fk_tr_product_desc FOREIGN KEY (hs_code, classification_code)
    REFERENCES product_descriptions (hs_code, classification_code)
);

-- Indexes on the columns most questions filter or join on
CREATE INDEX ix_tr_partner     ON trade_records (partner_code);
CREATE INDEX ix_tr_product     ON trade_records (hs_code, classification_code);
CREATE INDEX ix_tr_year_flow   ON trade_records (period_year, flow_code);

------------------------------------------------------------
-- 10. WORLD_TOTALS: the "World" rows (partnerCode = 0), kept apart for rule 2
------------------------------------------------------------
CREATE TABLE world_totals (
  period_year      NUMBER(4)     CONSTRAINT fk_wt_period REFERENCES periods (period_year),
  flow_code        VARCHAR2(2)   CONSTRAINT fk_wt_flow REFERENCES flow_types (flow_code),
  hs_code          VARCHAR2(4)   CONSTRAINT fk_wt_product REFERENCES products (hs_code),
  trade_value_usd  NUMBER(18,2)  CONSTRAINT nn_wt_value NOT NULL
                                 CONSTRAINT ck_wt_value CHECK (trade_value_usd >= 0),
  net_weight_kg    NUMBER        CONSTRAINT ck_wt_weight CHECK (net_weight_kg >= 0),
  CONSTRAINT pk_world_totals PRIMARY KEY (period_year, flow_code, hs_code)
);
