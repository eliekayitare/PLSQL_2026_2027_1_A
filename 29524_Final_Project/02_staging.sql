-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 02_staging.sql : staging tables for the 3 real CSV files
-- Run AFTER 01_schema.sql, in SQL Developer, connection "lecturer".
--
-- Why staging? Every column is plain text (VARCHAR2) so that the CSV
-- import never fails. Cleaning, checking and converting to the right
-- data types is done afterwards by PL/SQL (script 03), and bad rows are
-- saved in REJECTED_ROWS with the reason.
--
-- Source: Kaggle "Waste Management and Recycling in Indian Cities"
-- (Krishna Yadu), MIT licence.
-- =====================================================================

-- Optional clean-up (uncomment only to rebuild):
-- DROP TABLE stg_waste_20k PURGE;
-- DROP TABLE stg_waste_landfill PURGE;
-- DROP TABLE stg_cities PURGE;

-- File: Waste_Management_India_20K.csv (25,203 rows, 42 columns)
CREATE TABLE stg_waste_20k (
  record_id                            VARCHAR2(200),
  city                                 VARCHAR2(200),
  state                                VARCHAR2(200),
  region                               VARCHAR2(200),
  city_category                        VARCHAR2(200),
  year                                 VARCHAR2(200),
  month                                VARCHAR2(200),
  season                               VARCHAR2(200),
  population                           VARCHAR2(200),
  population_density                   VARCHAR2(200),
  urbanization_rate                    VARCHAR2(200),
  waste_type                           VARCHAR2(200),
  daily_waste_generation_tons          VARCHAR2(200),
  waste_per_capita_kg                  VARCHAR2(200),
  collection_efficiency_percentage     VARCHAR2(200),
  waste_segregation_rate               VARCHAR2(200),
  recycling_rate                       VARCHAR2(200),
  composting_rate                      VARCHAR2(200),
  landfill_dependency_rate             VARCHAR2(200),
  waste_processing_capacity            VARCHAR2(200),
  treatment_method                     VARCHAR2(200),
  municipal_efficiency_score           VARCHAR2(200),
  awareness_campaigns_count            VARCHAR2(200),
  smart_bins_count                     VARCHAR2(200),
  waste_collection_vehicles            VARCHAR2(200),
  garbage_collection_frequency         VARCHAR2(200),
  worker_count                         VARCHAR2(200),
  waste_management_budget_inr          VARCHAR2(200),
  cost_per_ton_inr                     VARCHAR2(200),
  carbon_emission_from_waste           VARCHAR2(200),
  landfill_capacity_tons               VARCHAR2(200),
  landfill_remaining_capacity          VARCHAR2(200),
  latitude                             VARCHAR2(200),
  longitude                            VARCHAR2(200),
  air_quality_index                    VARCHAR2(200),
  rainfall_mm                          VARCHAR2(200),
  tourism_impact_score                 VARCHAR2(200),
  industrial_activity_level            VARCHAR2(200),
  population_growth_rate               VARCHAR2(200),
  sustainability_index                 VARCHAR2(200),
  waste_management_performance_level   VARCHAR2(200),
  sustainability_category              VARCHAR2(200)
);

-- File: Waste_Management_and_Recycling_India.csv (850 rows, 13 columns)
CREATE TABLE stg_waste_landfill (
  city_district                        VARCHAR2(200),
  waste_type                           VARCHAR2(200),
  waste_generated_tons_day             VARCHAR2(200),
  recycling_rate_pct                   VARCHAR2(200),
  population_density                   VARCHAR2(200),
  municipal_efficiency_score           VARCHAR2(200),
  disposal_method                      VARCHAR2(200),
  cost_per_ton_inr                     VARCHAR2(200),
  awareness_campaigns_count            VARCHAR2(200),
  landfill_name                        VARCHAR2(200),
  landfill_location                    VARCHAR2(200),
  landfill_capacity_tons               VARCHAR2(200),
  year                                 VARCHAR2(200)
);

-- File: cities_master.csv (130 rows, 8 columns)
CREATE TABLE stg_cities (
  city                                 VARCHAR2(200),
  state                                VARCHAR2(200),
  region                               VARCHAR2(200),
  city_category                        VARCHAR2(200),
  latitude                             VARCHAR2(200),
  longitude                            VARCHAR2(200),
  is_tourist                           VARCHAR2(200),
  is_hill_station                      VARCHAR2(200)
);

-- After importing the three CSV files (see the steps in the chat),
-- run this check. Expected: 25203, 850 and 130.
SELECT 'stg_waste_20k' AS table_name, COUNT(*) AS row_count FROM stg_waste_20k
UNION ALL
SELECT 'stg_waste_landfill', COUNT(*) FROM stg_waste_landfill
UNION ALL
SELECT 'stg_cities', COUNT(*) FROM stg_cities;
