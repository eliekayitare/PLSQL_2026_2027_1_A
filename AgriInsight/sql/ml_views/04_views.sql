-- =====================================================================
-- 04_views.sql  –  reporting and machine-learning views
-- Run as AGRI (via install.sql).
-- Yield statistics exclude records flagged YIELD_OUTLIER by AGRI_VALIDATE_PKG
-- (column IS_YIELD_OUTLIER) unless stated otherwise. Weighted figures use the
-- survey weight of the plot-season (survey estimates); unweighted figures
-- describe the sample.
-- =====================================================================

PROMPT Creating V_PRODUCTION_DETAIL
CREATE OR REPLACE VIEW V_PRODUCTION_DETAIL AS
SELECT pr.PRODUCTION_ID,
       pr.CROP_ID,
       c.CROP_NAME,
       se.SEASON_ID,
       se.SEASON_CODE,
       se.SEASON_LETTER,
       se.AGRIC_YEAR,
       se.START_DATE           AS SEASON_START,
       pv.PROVINCE_ID,
       pv.PROVINCE_NAME,
       d.DISTRICT_ID,
       d.DISTRICT_NAME,
       f.FARMER_ID,
       f.FARMER_CODE,
       fm.FARM_ID,
       fm.FARM_CODE,
       pl.PLOT_ID,
       pl.PLOT_CODE,
       ps.PLOT_SEASON_ID,
       ps.PLOT_AREA_HA,
       ps.SURVEY_WEIGHT,
       pr.HARVEST_CYCLE,
       pr.AREA_SHARE_PCT,
       pr.CULTIVATED_AREA_HA,
       pr.SEED_TYPE_CODE,
       pr.HARVESTED_KG,
       pr.REMAINING_KG,
       pr.TOTAL_HARVEST_KG,
       pr.HARVEST_STATUS,
       pr.YIELD_KG_HA,
       ap.ORGANIC_FERTILIZER_USED,
       ap.INORGANIC_FERTILIZER_USED,
       ap.PESTICIDE_USED,
       ap.IRRIGATED,
       ap.ANTI_EROSION_USED,
       ap.MECHANISATION_USED,
       ap.AGROFORESTRY_USED,
       CASE WHEN EXISTS (SELECT 1 FROM DATA_QUALITY_ISSUE q
                          WHERE q.TABLE_NAME = 'PRODUCTION_RECORD'
                            AND q.RECORD_ID  = pr.PRODUCTION_ID
                            AND q.RULE_CODE  = 'YIELD_OUTLIER'
                            AND q.STATUS     = 'OPEN')
            THEN 'Y' ELSE 'N' END AS IS_YIELD_OUTLIER
FROM   PRODUCTION_RECORD pr
JOIN   PLOT_SEASON ps          ON ps.PLOT_SEASON_ID = pr.PLOT_SEASON_ID
JOIN   AGRI_SEASON se          ON se.SEASON_ID      = ps.SEASON_ID
JOIN   PLOT pl                 ON pl.PLOT_ID        = ps.PLOT_ID
JOIN   FARM fm                 ON fm.FARM_ID        = pl.FARM_ID
JOIN   FARMER f                ON f.FARMER_ID       = fm.FARMER_ID
JOIN   DISTRICT d              ON d.DISTRICT_ID     = fm.DISTRICT_ID
JOIN   PROVINCE pv             ON pv.PROVINCE_ID    = d.PROVINCE_ID
JOIN   CROP c                  ON c.CROP_ID         = pr.CROP_ID
LEFT JOIN AGRICULTURAL_PRACTICE ap ON ap.PLOT_SEASON_ID = ps.PLOT_SEASON_ID;

PROMPT Creating V_YIELD_SUMMARY
-- one row per crop, season and district
CREATE OR REPLACE VIEW V_YIELD_SUMMARY AS
SELECT CROP_ID, CROP_NAME, SEASON_ID, SEASON_CODE, DISTRICT_ID, DISTRICT_NAME, PROVINCE_NAME,
       COUNT(*)                                                     AS PRODUCTION_RECORDS,
       COUNT(YIELD_KG_HA)                                           AS RECORDS_WITH_YIELD,
       ROUND(SUM(CULTIVATED_AREA_HA), 4)                            AS CULTIVATED_AREA_HA,
       ROUND(SUM(TOTAL_HARVEST_KG), 1)                              AS HARVEST_KG,
       ROUND(AVG(YIELD_KG_HA), 1)                                   AS MEAN_YIELD_KG_HA,
       ROUND(MEDIAN(YIELD_KG_HA), 1)                                AS MEDIAN_YIELD_KG_HA,
       -- area-weighted yield: total harvest / total area, records with both values
       ROUND(SUM(CASE WHEN YIELD_KG_HA IS NOT NULL THEN TOTAL_HARVEST_KG END)
             / NULLIF(SUM(CASE WHEN YIELD_KG_HA IS NOT NULL THEN CULTIVATED_AREA_HA END), 0), 1)
                                                                    AS AREA_WEIGHTED_YIELD_KG_HA,
       ROUND(SUM(TOTAL_HARVEST_KG * SURVEY_WEIGHT), 0)              AS EST_TOTAL_PRODUCTION_KG
FROM   V_PRODUCTION_DETAIL
WHERE  IS_YIELD_OUTLIER = 'N'
GROUP  BY CROP_ID, CROP_NAME, SEASON_ID, SEASON_CODE, DISTRICT_ID, DISTRICT_NAME, PROVINCE_NAME;

PROMPT Creating V_SEASON_PRODUCTION
-- one row per crop and season (all districts)
CREATE OR REPLACE VIEW V_SEASON_PRODUCTION AS
SELECT d.CROP_ID, d.CROP_NAME, d.SEASON_ID, d.SEASON_CODE, d.SEASON_START,
       COUNT(*)                                        AS PRODUCTION_RECORDS,
       ROUND(SUM(d.CULTIVATED_AREA_HA), 4)             AS CULTIVATED_AREA_HA,
       ROUND(SUM(d.TOTAL_HARVEST_KG), 1)               AS HARVEST_KG,
       ROUND(SUM(d.TOTAL_HARVEST_KG * d.SURVEY_WEIGHT), 0) AS EST_TOTAL_PRODUCTION_KG,
       ROUND(MEDIAN(d.YIELD_KG_HA), 1)                 AS MEDIAN_YIELD_KG_HA
FROM   V_PRODUCTION_DETAIL d
WHERE  d.IS_YIELD_OUTLIER = 'N'
GROUP  BY d.CROP_ID, d.CROP_NAME, d.SEASON_ID, d.SEASON_CODE, d.SEASON_START;

PROMPT Creating V_ML_TRAINING_DATA
-- Rule 17: features only describe the crop, place, plot, farmer and practices.
-- Harvest quantities are NOT features; the target is a separate column.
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

PROMPT Creating V_OPEN_DQ_ISSUES
CREATE OR REPLACE VIEW V_OPEN_DQ_ISSUES AS
SELECT RULE_CODE, SEVERITY, TABLE_NAME, COUNT(*) AS OPEN_ISSUES, MAX(DETECTED_AT) AS LAST_DETECTED
FROM   DATA_QUALITY_ISSUE
WHERE  STATUS = 'OPEN'
GROUP  BY RULE_CODE, SEVERITY, TABLE_NAME;

PROMPT Creating V_LOAD_HISTORY
CREATE OR REPLACE VIEW V_LOAD_HISTORY AS
SELECT r.RUN_ID, r.SOURCE_LOAD_ID, r.STATUS, r.STARTED_AT, r.FINISHED_AT, r.STARTED_BY,
       r.FINISHED_AT - r.STARTED_AT AS DURATION, r.MESSAGE,
       (SELECT SUM(d.ROWS_MERGED) FROM LOAD_RUN_DETAIL d WHERE d.RUN_ID = r.RUN_ID) AS ROWS_MERGED
FROM   LOAD_RUN r;
