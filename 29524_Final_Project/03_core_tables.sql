-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 03_core_tables.sql : clean tables that will hold the real dataset
-- Run AFTER 01_schema.sql and 02_staging.sql (staging tables loaded).
--
-- The staging tables hold raw text. These tables hold the CLEAN data,
-- with proper data types, keys and CHECK constraints. The PL/SQL loader
-- (script 04) copies rows from staging into these tables, and sends bad
-- rows to REJECTED_ROWS with the reason.
-- =====================================================================

-- Optional clean-up (uncomment only to rebuild):
-- DROP TABLE waste_records PURGE;
-- DROP TABLE landfill_sites PURGE;
-- DROP TABLE city_aliases PURGE;
-- DROP TABLE waste_type_map PURGE;
-- DROP TABLE cities PURGE;

-- ---------------------------------------------------------------------
-- 1. CITIES : the 130 cities (from cities_master.csv)
-- ---------------------------------------------------------------------
CREATE TABLE cities (
  city_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  city_name        VARCHAR2(100) NOT NULL UNIQUE,
  state_name       VARCHAR2(100) NOT NULL,
  region           VARCHAR2(20)  NOT NULL,
  city_category    VARCHAR2(10)  NOT NULL,
  latitude         NUMBER(9,6),
  longitude        NUMBER(9,6),
  is_tourist       CHAR(1) DEFAULT 'N' NOT NULL,
  is_hill_station  CHAR(1) DEFAULT 'N' NOT NULL,
  CONSTRAINT ck_city_region CHECK (region IN
    ('North','South','East','West','Central','Northeast')),
  CONSTRAINT ck_city_category CHECK (city_category IN
    ('Metro','Tier-1','Tier-2','Tier-3')),
  CONSTRAINT ck_city_lat CHECK (latitude IS NULL OR latitude BETWEEN 6 AND 38),
  CONSTRAINT ck_city_lon CHECK (longitude IS NULL OR longitude BETWEEN 68 AND 98),
  CONSTRAINT ck_city_tourist CHECK (is_tourist IN ('Y','N')),
  CONSTRAINT ck_city_hill CHECK (is_hill_station IN ('Y','N'))
);

-- ---------------------------------------------------------------------
-- 2. CITY_ALIASES : other spellings of a city name
--    (the landfill file says "Bengaluru", the master says "Bangalore")
-- ---------------------------------------------------------------------
CREATE TABLE city_aliases (
  alias_name   VARCHAR2(100) PRIMARY KEY,
  city_name    VARCHAR2(100) NOT NULL,
  CONSTRAINT fk_alias_city FOREIGN KEY (city_name) REFERENCES cities(city_name)
);

-- ---------------------------------------------------------------------
-- 3. WASTE_TYPE_MAP : links the 9 waste types of the dataset to the
--    6 waste categories used by our bins (this connects the real data
--    to the live monitoring part of the system)
-- ---------------------------------------------------------------------
CREATE TABLE waste_type_map (
  waste_type   VARCHAR2(30) PRIMARY KEY,
  category_id  NUMBER NOT NULL,
  CONSTRAINT fk_wtm_category FOREIGN KEY (category_id)
    REFERENCES waste_categories(category_id)
);

INSERT INTO waste_type_map SELECT 'Organic',      category_id FROM waste_categories WHERE category_name = 'Organic';
INSERT INTO waste_type_map SELECT 'Plastic',      category_id FROM waste_categories WHERE category_name = 'Recyclable';
INSERT INTO waste_type_map SELECT 'Paper',        category_id FROM waste_categories WHERE category_name = 'Recyclable';
INSERT INTO waste_type_map SELECT 'Metal',        category_id FROM waste_categories WHERE category_name = 'Recyclable';
INSERT INTO waste_type_map SELECT 'Glass',        category_id FROM waste_categories WHERE category_name = 'Recyclable';
INSERT INTO waste_type_map SELECT 'E-Waste',      category_id FROM waste_categories WHERE category_name = 'Electronic';
INSERT INTO waste_type_map SELECT 'Hazardous',    category_id FROM waste_categories WHERE category_name = 'Hazardous';
INSERT INTO waste_type_map SELECT 'Biomedical',   category_id FROM waste_categories WHERE category_name = 'Hazardous';
INSERT INTO waste_type_map SELECT 'Construction', category_id FROM waste_categories WHERE category_name = 'General';

-- ---------------------------------------------------------------------
-- 4. WASTE_RECORDS : the main data, one row per city, month and waste type
--    (from Waste_Management_India_20K.csv, 25,203 rows)
-- ---------------------------------------------------------------------
CREATE TABLE waste_records (
  record_id                   VARCHAR2(20) PRIMARY KEY,
  city_id                     NUMBER NOT NULL,
  record_year                 NUMBER(4) NOT NULL,
  record_month                NUMBER(2) NOT NULL,
  season                      VARCHAR2(10) NOT NULL,
  waste_type                  VARCHAR2(30) NOT NULL,
  population                  NUMBER NOT NULL,
  population_density          NUMBER(10,1),
  urbanization_rate           NUMBER(5,1),
  daily_waste_tons            NUMBER(12,2) NOT NULL,
  waste_per_capita_kg         NUMBER(8,3),
  collection_efficiency_pct   NUMBER(5,1),
  segregation_rate_pct        NUMBER(5,1),
  recycling_rate_pct          NUMBER(5,1),
  composting_rate_pct         NUMBER(5,1),
  landfill_dependency_pct     NUMBER(5,1),
  processing_capacity_tons    NUMBER(12,2),
  treatment_method            VARCHAR2(20) NOT NULL,
  municipal_efficiency_score  NUMBER(4,1),
  awareness_campaigns         NUMBER(4),
  smart_bins_count            NUMBER(8),
  collection_vehicles         NUMBER(6),
  collection_frequency        NUMBER(2),
  worker_count                NUMBER(8),
  budget_inr                  NUMBER(16),
  cost_per_ton_inr            NUMBER(8),
  carbon_emission             NUMBER(14,2),
  landfill_capacity_tons      NUMBER(14),
  landfill_remaining_pct      NUMBER(5,1),
  air_quality_index           NUMBER(5),
  rainfall_mm                 NUMBER(7,1),
  tourism_impact_score        NUMBER(4,1),
  industrial_activity_level   NUMBER(4,1),
  population_growth_rate      NUMBER(5,2),
  sustainability_index        NUMBER(5,1),
  performance_level           VARCHAR2(10),
  sustainability_category     VARCHAR2(10),
  data_quality_flag           VARCHAR2(20) DEFAULT 'OK' NOT NULL,
  loaded_at                   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT fk_wr_city FOREIGN KEY (city_id) REFERENCES cities(city_id),
  CONSTRAINT fk_wr_waste_type FOREIGN KEY (waste_type) REFERENCES waste_type_map(waste_type),
  CONSTRAINT ck_wr_year CHECK (record_year BETWEEN 2015 AND 2030),
  CONSTRAINT ck_wr_month CHECK (record_month BETWEEN 1 AND 12),
  CONSTRAINT ck_wr_season CHECK (season IN ('Winter','Summer','Monsoon')),
  CONSTRAINT ck_wr_treatment CHECK (treatment_method IN
    ('Landfill','Recycling','Composting','Biogas','Incineration','Waste_to_Energy')),
  CONSTRAINT ck_wr_level CHECK (performance_level IS NULL OR performance_level IN ('Low','Medium','High')),
  CONSTRAINT ck_wr_sust CHECK (sustainability_category IS NULL OR sustainability_category IN
    ('Poor','Average','Good','Excellent')),
  CONSTRAINT ck_wr_population CHECK (population > 0),
  CONSTRAINT ck_wr_tons CHECK (daily_waste_tons >= 0),
  CONSTRAINT ck_wr_pct CHECK (
        collection_efficiency_pct BETWEEN 0 AND 100
    AND segregation_rate_pct      BETWEEN 0 AND 100
    AND recycling_rate_pct        BETWEEN 0 AND 100
    AND composting_rate_pct       BETWEEN 0 AND 100
    AND landfill_dependency_pct   BETWEEN 0 AND 100
    AND landfill_remaining_pct    BETWEEN 0 AND 100),
  CONSTRAINT ck_wr_flag CHECK (data_quality_flag IN ('OK','RATES_OVER_100'))
);
CREATE INDEX ix_wr_city_year ON waste_records (city_id, record_year, record_month);
CREATE INDEX ix_wr_waste_type ON waste_records (waste_type);

-- ---------------------------------------------------------------------
-- 5. LANDFILL_SITES : one landfill per city (from the 850-row file)
-- ---------------------------------------------------------------------
CREATE TABLE landfill_sites (
  landfill_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  landfill_name    VARCHAR2(150) NOT NULL UNIQUE,
  city_id          NUMBER NOT NULL,
  latitude         NUMBER(9,4),
  longitude        NUMBER(9,4),
  capacity_tons    NUMBER(14) NOT NULL,
  CONSTRAINT fk_landfill_city FOREIGN KEY (city_id) REFERENCES cities(city_id),
  CONSTRAINT ck_landfill_cap CHECK (capacity_tons > 0)
);

COMMIT;

-- Quick check: expect 5 new tables, and 9 rows in WASTE_TYPE_MAP
SELECT table_name FROM user_tables
WHERE table_name IN ('CITIES','CITY_ALIASES','WASTE_TYPE_MAP','WASTE_RECORDS','LANDFILL_SITES')
ORDER BY table_name;
SELECT COUNT(*) AS waste_type_map_rows FROM waste_type_map;
