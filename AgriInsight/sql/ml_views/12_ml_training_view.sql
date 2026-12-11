-- =====================================================================
-- 12_ml_training_view.sql - adds identifiers to the training view
-- Run as AGRI. Safe to re-run.
--
-- New columns: FARMER_ID (to split the data by household), SEASON_CODE,
-- CROP_NAME and DISTRICT_NAME (labels for charts). None of them is a model
-- input. The features and the target are unchanged.
-- =====================================================================

-- Rule 17: features only describe the crop, place, plot, farmer and practices.
-- Harvest quantities are never features; the target is a separate column.
CREATE OR REPLACE VIEW V_ML_TRAINING_DATA AS
SELECT d.PRODUCTION_ID,
       -- identifiers and labels: never features
       d.FARMER_ID,                     -- grouping key, keeps a household out of both train and test
       d.SEASON_CODE,
       d.CROP_NAME,
       d.DISTRICT_NAME,
       -- features
       d.CROP_ID,
       d.DISTRICT_ID,
       d.PROVINCE_ID,
       d.SEASON_LETTER,
       d.PLOT_AREA_HA,
       d.AREA_SHARE_PCT,
       d.CULTIVATED_AREA_HA,
       pr.PLANTING_DENSITY_PCT,
       pr.SOWING_PERIOD_CODE,
       d.SEED_TYPE_CODE,
       d.ORGANIC_FERTILIZER_USED,
       d.INORGANIC_FERTILIZER_USED,
       d.PESTICIDE_USED,
       d.IRRIGATED,
       d.ANTI_EROSION_USED,
       d.MECHANISATION_USED,
       d.AGROFORESTRY_USED,
       f.SEX                  AS FARMER_SEX,
       f.AGE_AT_SURVEY        AS FARMER_AGE,
       f.CONSUMPTION_QUINTILE,
       -- target (never a feature)
       d.YIELD_KG_HA          AS TARGET_YIELD_KG_HA
FROM   V_PRODUCTION_DETAIL d
JOIN   PRODUCTION_RECORD pr ON pr.PRODUCTION_ID = d.PRODUCTION_ID
JOIN   FARMER f             ON f.FARMER_ID      = d.FARMER_ID
WHERE  d.YIELD_KG_HA IS NOT NULL
AND    d.IS_YIELD_OUTLIER = 'N';

-- the package that reads the view recompiles itself on first use; this makes it explicit
ALTER PACKAGE AGRI_ML_PKG COMPILE BODY;

SELECT COUNT(*) AS TRAINING_ROWS FROM V_ML_TRAINING_DATA;
