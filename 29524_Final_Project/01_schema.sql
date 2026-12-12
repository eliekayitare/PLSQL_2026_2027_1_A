-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 01_schema.sql : core tables, keys, constraints, seed settings
-- Target: Oracle 12c or later (identity columns), e.g. Oracle XE 18c/21c
-- Run in SQL Developer as the project schema owner (not SYS/SYSTEM).
-- Staging tables and the real-data loader come in a later script,
-- once the dataset columns are known.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Optional clean-up (uncomment only when you want to rebuild from zero)
-- ---------------------------------------------------------------------
-- DROP TABLE audit_log CASCADE CONSTRAINTS;
-- DROP TABLE rejected_rows CASCADE CONSTRAINTS;
-- DROP TABLE waste_outcomes CASCADE CONSTRAINTS;
-- DROP TABLE collection_tasks CASCADE CONSTRAINTS;
-- DROP TABLE alerts CASCADE CONSTRAINTS;
-- DROP TABLE sensor_readings CASCADE CONSTRAINTS;
-- DROP TABLE bins CASCADE CONSTRAINTS;
-- DROP TABLE drivers CASCADE CONSTRAINTS;
-- DROP TABLE truck_categories CASCADE CONSTRAINTS;
-- DROP TABLE trucks CASCADE CONSTRAINTS;
-- DROP TABLE app_users CASCADE CONSTRAINTS;
-- DROP TABLE waste_categories CASCADE CONSTRAINTS;
-- DROP TABLE disposal_sites CASCADE CONSTRAINTS;
-- DROP TABLE areas CASCADE CONSTRAINTS;
-- DROP TABLE system_settings CASCADE CONSTRAINTS;

-- ---------------------------------------------------------------------
-- 1. AREAS : parts of the city where bins are located
-- ---------------------------------------------------------------------
CREATE TABLE areas (
  area_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  area_name   VARCHAR2(100) NOT NULL,
  district    VARCHAR2(100) NOT NULL,
  CONSTRAINT uq_areas_name UNIQUE (area_name, district)
);

-- ---------------------------------------------------------------------
-- 2. DISPOSAL_SITES : where waste is taken after collection
-- ---------------------------------------------------------------------
CREATE TABLE disposal_sites (
  site_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  site_name   VARCHAR2(150) NOT NULL UNIQUE,
  site_type   VARCHAR2(30) NOT NULL,
  area_id     NUMBER,
  CONSTRAINT ck_site_type CHECK (site_type IN
    ('LANDFILL','RECYCLING_PLANT','COMPOSTING','HAZARDOUS_TREATMENT',
     'EWASTE_RECOVERY','LIQUID_TREATMENT')),
  CONSTRAINT fk_site_area FOREIGN KEY (area_id) REFERENCES areas(area_id)
);

-- ---------------------------------------------------------------------
-- 3. WASTE_CATEGORIES : the six waste types and their default site
-- ---------------------------------------------------------------------
CREATE TABLE waste_categories (
  category_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_name    VARCHAR2(60) NOT NULL UNIQUE,
  recyclable_flag  CHAR(1) DEFAULT 'N' NOT NULL,
  site_id          NUMBER,
  description      VARCHAR2(300),
  CONSTRAINT ck_cat_recyclable CHECK (recyclable_flag IN ('Y','N')),
  CONSTRAINT fk_cat_site FOREIGN KEY (site_id) REFERENCES disposal_sites(site_id)
);

-- ---------------------------------------------------------------------
-- 4. APP_USERS : people who use the system (role + active status)
--    Every PL/SQL action will check role and status in this table.
-- ---------------------------------------------------------------------
CREATE TABLE app_users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username    VARCHAR2(50) NOT NULL UNIQUE,
  full_name   VARCHAR2(120) NOT NULL,
  role_name   VARCHAR2(20) NOT NULL,
  status      VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  created_at  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ck_user_role CHECK (role_name IN ('ADMIN','OPERATOR','DRIVER')),
  CONSTRAINT ck_user_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

-- ---------------------------------------------------------------------
-- 5. TRUCKS and which waste categories each truck may carry
-- ---------------------------------------------------------------------
CREATE TABLE trucks (
  truck_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  plate_number  VARCHAR2(20) NOT NULL UNIQUE,
  capacity_kg   NUMBER(8,2) NOT NULL,
  status        VARCHAR2(15) DEFAULT 'AVAILABLE' NOT NULL,
  CONSTRAINT ck_truck_capacity CHECK (capacity_kg > 0),
  CONSTRAINT ck_truck_status CHECK (status IN ('AVAILABLE','BUSY','MAINTENANCE'))
);

CREATE TABLE truck_categories (
  truck_id     NUMBER NOT NULL,
  category_id  NUMBER NOT NULL,
  CONSTRAINT pk_truck_categories PRIMARY KEY (truck_id, category_id),
  CONSTRAINT fk_tc_truck FOREIGN KEY (truck_id) REFERENCES trucks(truck_id),
  CONSTRAINT fk_tc_category FOREIGN KEY (category_id) REFERENCES waste_categories(category_id)
);

-- ---------------------------------------------------------------------
-- 6. DRIVERS : a driver is an app user linked to a truck
-- ---------------------------------------------------------------------
CREATE TABLE drivers (
  driver_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    NUMBER NOT NULL UNIQUE,
  truck_id   NUMBER,
  phone      VARCHAR2(20),
  CONSTRAINT fk_driver_user FOREIGN KEY (user_id) REFERENCES app_users(user_id),
  CONSTRAINT fk_driver_truck FOREIGN KEY (truck_id) REFERENCES trucks(truck_id)
);

-- ---------------------------------------------------------------------
-- 7. BINS : each bin has a unique ID, a location, an area and a category
-- ---------------------------------------------------------------------
CREATE TABLE bins (
  bin_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  bin_code        VARCHAR2(30) NOT NULL UNIQUE,
  area_id         NUMBER NOT NULL,
  category_id     NUMBER NOT NULL,
  latitude        NUMBER(9,6),
  longitude       NUMBER(9,6),
  capacity_liters NUMBER(7,1) NOT NULL,
  fill_level_pct  NUMBER(5,2) DEFAULT 0 NOT NULL,
  status          VARCHAR2(10) DEFAULT 'GREEN' NOT NULL,
  installed_date  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ck_bin_capacity CHECK (capacity_liters > 0),
  CONSTRAINT ck_bin_fill CHECK (fill_level_pct BETWEEN 0 AND 100),
  CONSTRAINT ck_bin_status CHECK (status IN ('GREEN','YELLOW','RED','OFFLINE')),
  CONSTRAINT fk_bin_area FOREIGN KEY (area_id) REFERENCES areas(area_id),
  CONSTRAINT fk_bin_category FOREIGN KEY (category_id) REFERENCES waste_categories(category_id)
);

-- ---------------------------------------------------------------------
-- 8. SENSOR_READINGS : readings sent by the bin sensors
-- ---------------------------------------------------------------------
CREATE TABLE sensor_readings (
  reading_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  bin_id          NUMBER NOT NULL,
  fill_level_pct  NUMBER(5,2) NOT NULL,
  weight_kg       NUMBER(8,2),
  temperature_c   NUMBER(5,1),
  reading_time    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_read_fill CHECK (fill_level_pct BETWEEN 0 AND 100),
  CONSTRAINT ck_read_weight CHECK (weight_kg IS NULL OR weight_kg >= 0),
  CONSTRAINT fk_read_bin FOREIGN KEY (bin_id) REFERENCES bins(bin_id)
);
CREATE INDEX ix_readings_bin_time ON sensor_readings (bin_id, reading_time);

-- ---------------------------------------------------------------------
-- 9. ALERTS : created automatically when a bin needs attention
-- ---------------------------------------------------------------------
CREATE TABLE alerts (
  alert_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  bin_id      NUMBER NOT NULL,
  alert_type  VARCHAR2(20) NOT NULL,
  message     VARCHAR2(300),
  status      VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  created_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_alert_type CHECK (alert_type IN
    ('FULL','NEARLY_FULL','PREDICTED_FULL','CONDITION','OFFLINE')),
  CONSTRAINT ck_alert_status CHECK (status IN ('OPEN','RESOLVED')),
  CONSTRAINT fk_alert_bin FOREIGN KEY (bin_id) REFERENCES bins(bin_id)
);

-- ---------------------------------------------------------------------
-- 10. COLLECTION_TASKS : a truck is sent to collect a bin
-- ---------------------------------------------------------------------
CREATE TABLE collection_tasks (
  task_id              NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  bin_id               NUMBER NOT NULL,
  truck_id             NUMBER NOT NULL,
  assigned_by          NUMBER,
  assigned_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  collected_at         TIMESTAMP,
  weight_collected_kg  NUMBER(8,2),
  status               VARCHAR2(12) DEFAULT 'ASSIGNED' NOT NULL,
  CONSTRAINT ck_task_status CHECK (status IN ('ASSIGNED','COLLECTED','CANCELLED')),
  CONSTRAINT ck_task_weight CHECK (weight_collected_kg IS NULL OR weight_collected_kg >= 0),
  CONSTRAINT fk_task_bin FOREIGN KEY (bin_id) REFERENCES bins(bin_id),
  CONSTRAINT fk_task_truck FOREIGN KEY (truck_id) REFERENCES trucks(truck_id),
  CONSTRAINT fk_task_user FOREIGN KEY (assigned_by) REFERENCES app_users(user_id)
);

-- Business rule enforced by the database itself:
-- a bin can have only ONE open (ASSIGNED) task at a time.
CREATE UNIQUE INDEX uq_one_open_task_per_bin
  ON collection_tasks (CASE WHEN status = 'ASSIGNED' THEN bin_id END);

-- ---------------------------------------------------------------------
-- 11. WASTE_OUTCOMES : where each collected load ended up
-- ---------------------------------------------------------------------
CREATE TABLE waste_outcomes (
  outcome_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  task_id     NUMBER NOT NULL UNIQUE,
  outcome     VARCHAR2(15) NOT NULL,
  site_id     NUMBER NOT NULL,
  recorded_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_outcome CHECK (outcome IN
    ('RECYCLED','COMPOSTED','LANDFILLED','TREATED','RECOVERED')),
  CONSTRAINT fk_outcome_task FOREIGN KEY (task_id) REFERENCES collection_tasks(task_id),
  CONSTRAINT fk_outcome_site FOREIGN KEY (site_id) REFERENCES disposal_sites(site_id)
);

-- ---------------------------------------------------------------------
-- 12. SYSTEM_SETTINGS : thresholds the administrator can change
-- ---------------------------------------------------------------------
CREATE TABLE system_settings (
  setting_name   VARCHAR2(50) PRIMARY KEY,
  setting_value  NUMBER NOT NULL,
  description    VARCHAR2(200)
);

-- ---------------------------------------------------------------------
-- 13. AUDIT_LOG : history of important changes (who, what, when)
-- ---------------------------------------------------------------------
CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name  VARCHAR2(30) NOT NULL,
  action      VARCHAR2(10) NOT NULL,
  record_id   VARCHAR2(50),
  old_value   VARCHAR2(1000),
  new_value   VARCHAR2(1000),
  changed_by  VARCHAR2(60) DEFAULT SYS_CONTEXT('USERENV','SESSION_USER'),
  changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE'))
);

-- ---------------------------------------------------------------------
-- 14. REJECTED_ROWS : bad rows from the real dataset, kept with the reason
-- ---------------------------------------------------------------------
CREATE TABLE rejected_rows (
  reject_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_name  VARCHAR2(100) NOT NULL,
  row_data     VARCHAR2(4000),
  reason       VARCHAR2(300) NOT NULL,
  rejected_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

-- ---------------------------------------------------------------------
-- Seed data: thresholds and the six waste categories
-- ---------------------------------------------------------------------
INSERT INTO system_settings VALUES ('FULL_THRESHOLD_PCT', 80, 'Fill level at or above which a bin is RED');
INSERT INTO system_settings VALUES ('NEARLY_FULL_THRESHOLD_PCT', 50, 'Fill level at or above which a bin is YELLOW');
INSERT INTO system_settings VALUES ('MAX_TEMPERATURE_C', 60, 'Temperature above which a CONDITION alert is raised');

INSERT INTO disposal_sites (site_name, site_type) VALUES ('Composting Site', 'COMPOSTING');
INSERT INTO disposal_sites (site_name, site_type) VALUES ('Recycling Facility', 'RECYCLING_PLANT');
INSERT INTO disposal_sites (site_name, site_type) VALUES ('Hazardous Waste Treatment Facility', 'HAZARDOUS_TREATMENT');
INSERT INTO disposal_sites (site_name, site_type) VALUES ('E-Waste Recovery Facility', 'EWASTE_RECOVERY');
INSERT INTO disposal_sites (site_name, site_type) VALUES ('Landfill', 'LANDFILL');
INSERT INTO disposal_sites (site_name, site_type) VALUES ('Liquid Waste Treatment Site', 'LIQUID_TREATMENT');

INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'Organic', 'Y', site_id, 'Food scraps and garden waste' FROM disposal_sites WHERE site_type = 'COMPOSTING';
INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'Recyclable', 'Y', site_id, 'Plastic, metal, glass, paper' FROM disposal_sites WHERE site_type = 'RECYCLING_PLANT';
INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'Hazardous', 'N', site_id, 'Batteries, chemicals, medical items' FROM disposal_sites WHERE site_type = 'HAZARDOUS_TREATMENT';
INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'Electronic', 'Y', site_id, 'Phones, cables, appliances' FROM disposal_sites WHERE site_type = 'EWASTE_RECOVERY';
INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'General', 'N', site_id, 'Mixed non-recyclable waste' FROM disposal_sites WHERE site_type = 'LANDFILL';
INSERT INTO waste_categories (category_name, recyclable_flag, site_id, description)
  SELECT 'Liquid', 'N', site_id, 'Oils and used liquids' FROM disposal_sites WHERE site_type = 'LIQUID_TREATMENT';

COMMIT;

-- Quick check: you should see 14 tables and 6 categories
SELECT COUNT(*) AS tables_created FROM user_tables;
SELECT category_name, recyclable_flag FROM waste_categories;
