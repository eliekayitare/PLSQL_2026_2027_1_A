-- =====================================================================
-- 11_dashboard_pkg.sql - data for the website (AGRI_DASH_PKG): dashboard, admin and predictions
-- Run as AGRI, after install.sql. Safe to re-run.
--
-- Every function returns a ref cursor and checks the caller's role first,
-- exactly like AGRI_REPORT_PKG. Estimates use the survey weights, so they
-- describe all farming households, not only the sample.
-- =====================================================================

CREATE OR REPLACE PACKAGE AGRI_DASH_PKG AS

    -- latest season that has production data (used when p_season_code is NULL)
    FUNCTION LATEST_SEASON RETURN VARCHAR2;

    -- one row: headline numbers for a season and the season before it
    FUNCTION KPIS (p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;

    -- one row per indicator: share of plots or crops using a practice (weighted)
    FUNCTION INDICATORS (p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;

    -- crops ranked by estimated production, with their share of the total
    FUNCTION TOP_CROPS (p_season_code IN VARCHAR2 DEFAULT NULL, p_top_n IN NUMBER DEFAULT 10)
        RETURN SYS_REFCURSOR;

    -- estimated production per season for the p_top_n biggest crops
    FUNCTION CROP_TREND (p_top_n IN NUMBER DEFAULT 3) RETURN SYS_REFCURSOR;

    -- all 30 districts with estimated production and share (for the map)
    FUNCTION DISTRICT_MAP (p_season_code IN VARCHAR2 DEFAULT NULL, p_crop_id IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR;

    -- open data-quality findings grouped by rule (DATA_OFFICER and above)
    FUNCTION DQ_SUMMARY RETURN SYS_REFCURSOR;

    -- dataset loads from staging (DATA_OFFICER and above)
    FUNCTION LOAD_HISTORY RETURN SYS_REFCURSOR;

    -- application users without password hashes (ADMINISTRATOR only)
    FUNCTION LIST_USERS RETURN SYS_REFCURSOR;

    -- registered model versions with their scores (any user: the scores are public on purpose)
    FUNCTION MODEL_VERSIONS RETURN SYS_REFCURSOR;

    -- the caller's own predictions, with the likely range saved in INPUT_JSON
    FUNCTION PREDICTION_HISTORY (p_limit IN NUMBER DEFAULT 50) RETURN SYS_REFCURSOR;

END AGRI_DASH_PKG;
/

CREATE OR REPLACE PACKAGE BODY AGRI_DASH_PKG AS

    FUNCTION LATEST_SEASON RETURN VARCHAR2 IS
        v_code AGRI_SEASON.SEASON_CODE%TYPE;
    BEGIN
        SELECT MAX(SEASON_CODE) KEEP (DENSE_RANK LAST ORDER BY SEASON_START)
          INTO v_code
          FROM V_SEASON_PRODUCTION;
        RETURN v_code;
    END LATEST_SEASON;

    FUNCTION pick_season (p_season_code IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN NVL(UPPER(p_season_code), LATEST_SEASON);
    END pick_season;

    FUNCTION KPIS (p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c        SYS_REFCURSOR;
        v_season VARCHAR2(10);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_season := pick_season(p_season_code);
        OPEN c FOR
            WITH seasons AS (
                SELECT SEASON_CODE, LAG(SEASON_CODE) OVER (ORDER BY START_DATE) AS PREV_CODE
                  FROM AGRI_SEASON),
            prod AS (                       -- crop level: production
                SELECT d.SEASON_CODE,
                       SUM(d.TOTAL_HARVEST_KG * d.SURVEY_WEIGHT) AS EST_PRODUCTION_KG,
                       COUNT(*)                                  AS PRODUCTION_RECORDS,
                       COUNT(DISTINCT d.DISTRICT_ID)             AS DISTRICTS_COVERED
                  FROM V_PRODUCTION_DETAIL d
                 WHERE d.IS_YIELD_OUTLIER = 'N'
                 GROUP BY d.SEASON_CODE),
            plots AS (                      -- plot level: area, no double counting of mixed crops
                SELECT SEASON_CODE, SUM(PLOT_AREA_HA * SURVEY_WEIGHT) AS EST_AREA_HA
                  FROM (SELECT d.SEASON_CODE, d.PLOT_SEASON_ID,
                               MAX(d.PLOT_AREA_HA) AS PLOT_AREA_HA, MAX(d.SURVEY_WEIGHT) AS SURVEY_WEIGHT
                          FROM V_PRODUCTION_DETAIL d
                         GROUP BY d.SEASON_CODE, d.PLOT_SEASON_ID)
                 GROUP BY SEASON_CODE),
            hh AS (                         -- household level
                SELECT SEASON_CODE, SUM(W) AS EST_HOUSEHOLDS, COUNT(*) AS SAMPLE_HOUSEHOLDS
                  FROM (SELECT d.SEASON_CODE, d.FARMER_ID, MAX(d.SURVEY_WEIGHT) AS W
                          FROM V_PRODUCTION_DETAIL d
                         GROUP BY d.SEASON_CODE, d.FARMER_ID)
                 GROUP BY SEASON_CODE)
            SELECT s.SEASON_CODE,
                   s.PREV_CODE                                AS PREV_SEASON_CODE,
                   ROUND(a.EST_PRODUCTION_KG)                 AS EST_PRODUCTION_KG,
                   ROUND(pa.EST_PRODUCTION_KG)                AS PREV_EST_PRODUCTION_KG,
                   ROUND(pl.EST_AREA_HA)                      AS EST_AREA_HA,
                   ROUND(ppl.EST_AREA_HA)                     AS PREV_EST_AREA_HA,
                   ROUND(h.EST_HOUSEHOLDS)                    AS EST_HOUSEHOLDS,
                   ROUND(ph.EST_HOUSEHOLDS)                   AS PREV_EST_HOUSEHOLDS,
                   h.SAMPLE_HOUSEHOLDS,
                   a.PRODUCTION_RECORDS,
                   a.DISTRICTS_COVERED,
                   (SELECT COUNT(*) FROM DISTRICT)            AS DISTRICTS_TOTAL
              FROM seasons s
              LEFT JOIN prod  a   ON a.SEASON_CODE   = s.SEASON_CODE
              LEFT JOIN prod  pa  ON pa.SEASON_CODE  = s.PREV_CODE
              LEFT JOIN plots pl  ON pl.SEASON_CODE  = s.SEASON_CODE
              LEFT JOIN plots ppl ON ppl.SEASON_CODE = s.PREV_CODE
              LEFT JOIN hh    h   ON h.SEASON_CODE   = s.SEASON_CODE
              LEFT JOIN hh    ph  ON ph.SEASON_CODE  = s.PREV_CODE
             WHERE s.SEASON_CODE = v_season;
        RETURN c;
    END KPIS;

    FUNCTION INDICATORS (p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c        SYS_REFCURSOR;
        v_season VARCHAR2(10);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_season := pick_season(p_season_code);
        OPEN c FOR
            WITH ps AS (                    -- one row per plot and season
                SELECT d.PLOT_SEASON_ID, MAX(d.SURVEY_WEIGHT) AS W,
                       MAX(d.INORGANIC_FERTILIZER_USED) AS INORG, MAX(d.ORGANIC_FERTILIZER_USED) AS ORG,
                       MAX(d.IRRIGATED) AS IRR, MAX(d.ANTI_EROSION_USED) AS EROS
                  FROM V_PRODUCTION_DETAIL d
                 WHERE d.SEASON_CODE = v_season
                 GROUP BY d.PLOT_SEASON_ID),
            cr AS (                         -- one row per crop on a plot
                SELECT d.SURVEY_WEIGHT AS W, d.SEED_TYPE_CODE
                  FROM V_PRODUCTION_DETAIL d
                 WHERE d.SEASON_CODE = v_season AND d.SEED_TYPE_CODE IS NOT NULL)
            SELECT 'IMPROVED_SEEDS' AS INDICATOR_CODE, 'Improved seeds' AS INDICATOR_NAME,
                   ROUND(100 * SUM(CASE WHEN SEED_TYPE_CODE = 2 THEN W ELSE 0 END) / NULLIF(SUM(W), 0), 1) AS PCT,
                   COUNT(*) AS BASE_RECORDS, 1 AS SORT_ORDER
              FROM cr
            UNION ALL
            SELECT 'INORGANIC_FERTILIZER', 'Inorganic fertilizer',
                   ROUND(100 * SUM(CASE WHEN INORG = 'Y' THEN W ELSE 0 END) / NULLIF(SUM(CASE WHEN INORG IS NOT NULL THEN W END), 0), 1),
                   COUNT(INORG), 2
              FROM ps
            UNION ALL
            SELECT 'ORGANIC_FERTILIZER', 'Organic fertilizer',
                   ROUND(100 * SUM(CASE WHEN ORG = 'Y' THEN W ELSE 0 END) / NULLIF(SUM(CASE WHEN ORG IS NOT NULL THEN W END), 0), 1),
                   COUNT(ORG), 3
              FROM ps
            UNION ALL
            SELECT 'IRRIGATED', 'Irrigated plots',
                   ROUND(100 * SUM(CASE WHEN IRR = 'Y' THEN W ELSE 0 END) / NULLIF(SUM(CASE WHEN IRR IS NOT NULL THEN W END), 0), 1),
                   COUNT(IRR), 4
              FROM ps
            UNION ALL
            SELECT 'ANTI_EROSION', 'Anti-erosion measures',
                   ROUND(100 * SUM(CASE WHEN EROS = 'Y' THEN W ELSE 0 END) / NULLIF(SUM(CASE WHEN EROS IS NOT NULL THEN W END), 0), 1),
                   COUNT(EROS), 5
              FROM ps
             ORDER BY 5;   -- 5th column = SORT_ORDER (a name fails after UNION ALL here)
        RETURN c;
    END INDICATORS;

    FUNCTION TOP_CROPS (p_season_code IN VARCHAR2 DEFAULT NULL, p_top_n IN NUMBER DEFAULT 10)
        RETURN SYS_REFCURSOR IS
        c        SYS_REFCURSOR;
        v_season VARCHAR2(10);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_season := pick_season(p_season_code);
        OPEN c FOR
            SELECT * FROM (
                SELECT s.CROP_ID, s.CROP_NAME, s.SEASON_CODE,
                       s.EST_TOTAL_PRODUCTION_KG                       AS EST_PRODUCTION_KG,
                       ROUND(100 * s.EST_TOTAL_PRODUCTION_KG
                             / NULLIF(SUM(s.EST_TOTAL_PRODUCTION_KG) OVER (), 0), 1) AS SHARE_PCT,
                       s.PRODUCTION_RECORDS,
                       s.MEDIAN_YIELD_KG_HA
                  FROM V_SEASON_PRODUCTION s
                 WHERE s.SEASON_CODE = v_season
                 ORDER BY s.EST_TOTAL_PRODUCTION_KG DESC NULLS LAST)
             WHERE ROWNUM <= NVL(p_top_n, 10);
        RETURN c;
    END TOP_CROPS;

    FUNCTION CROP_TREND (p_top_n IN NUMBER DEFAULT 3) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            WITH big AS (
                SELECT CROP_ID FROM (
                    SELECT CROP_ID, SUM(EST_TOTAL_PRODUCTION_KG) AS TOTAL_KG
                      FROM V_SEASON_PRODUCTION
                     GROUP BY CROP_ID
                     ORDER BY TOTAL_KG DESC NULLS LAST)
                 WHERE ROWNUM <= NVL(p_top_n, 3))
            SELECT s.SEASON_CODE, s.SEASON_START, s.CROP_ID, s.CROP_NAME,
                   s.EST_TOTAL_PRODUCTION_KG AS EST_PRODUCTION_KG,
                   s.MEDIAN_YIELD_KG_HA
              FROM V_SEASON_PRODUCTION s
              JOIN big b ON b.CROP_ID = s.CROP_ID
             ORDER BY s.SEASON_START, s.CROP_NAME;
        RETURN c;
    END CROP_TREND;

    FUNCTION DISTRICT_MAP (p_season_code IN VARCHAR2 DEFAULT NULL, p_crop_id IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR IS
        c        SYS_REFCURSOR;
        v_season VARCHAR2(10);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_season := pick_season(p_season_code);
        OPEN c FOR
            WITH agg AS (
                SELECT d.DISTRICT_ID,
                       SUM(d.TOTAL_HARVEST_KG * d.SURVEY_WEIGHT) AS EST_PRODUCTION_KG,
                       ROUND(SUM(CASE WHEN d.YIELD_KG_HA IS NOT NULL THEN d.TOTAL_HARVEST_KG END)
                             / NULLIF(SUM(CASE WHEN d.YIELD_KG_HA IS NOT NULL THEN d.CULTIVATED_AREA_HA END), 0), 1)
                                                                 AS AREA_WEIGHTED_YIELD_KG_HA,
                       COUNT(*)                                  AS PRODUCTION_RECORDS
                  FROM V_PRODUCTION_DETAIL d
                 WHERE d.SEASON_CODE = v_season
                   AND (p_crop_id IS NULL OR d.CROP_ID = p_crop_id)
                   AND d.IS_YIELD_OUTLIER = 'N'
                 GROUP BY d.DISTRICT_ID)
            SELECT di.DISTRICT_ID, di.DISTRICT_NAME, pv.PROVINCE_NAME,
                   v_season                                    AS SEASON_CODE,
                   ROUND(a.EST_PRODUCTION_KG)                  AS EST_PRODUCTION_KG,
                   ROUND(100 * a.EST_PRODUCTION_KG / NULLIF(SUM(a.EST_PRODUCTION_KG) OVER (), 0), 1) AS SHARE_PCT,
                   a.AREA_WEIGHTED_YIELD_KG_HA,
                   NVL(a.PRODUCTION_RECORDS, 0)                AS PRODUCTION_RECORDS
              FROM DISTRICT di
              JOIN PROVINCE pv ON pv.PROVINCE_ID = di.PROVINCE_ID
              LEFT JOIN agg a  ON a.DISTRICT_ID  = di.DISTRICT_ID
             ORDER BY a.EST_PRODUCTION_KG DESC NULLS LAST, di.DISTRICT_NAME;
        RETURN c;
    END DISTRICT_MAP;

    FUNCTION DQ_SUMMARY RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        OPEN c FOR
            SELECT RULE_CODE, SEVERITY, TABLE_NAME, OPEN_ISSUES, LAST_DETECTED
              FROM V_OPEN_DQ_ISSUES
             ORDER BY CASE SEVERITY WHEN 'ERROR' THEN 1 WHEN 'WARNING' THEN 2 ELSE 3 END, OPEN_ISSUES DESC;
        RETURN c;
    END DQ_SUMMARY;

    FUNCTION LOAD_HISTORY RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        OPEN c FOR
            SELECT RUN_ID, SOURCE_LOAD_ID, STATUS, STARTED_AT, FINISHED_AT, STARTED_BY, ROWS_MERGED, MESSAGE
              FROM V_LOAD_HISTORY
             ORDER BY STARTED_AT DESC;
        RETURN c;
    END LOAD_HISTORY;

    FUNCTION LIST_USERS RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        OPEN c FOR
            SELECT u.USER_ID, u.USERNAME, u.FULL_NAME, u.EMAIL, u.ROLE_CODE, r.ROLE_NAME,
                   u.IS_ACTIVE, u.FAILED_LOGINS, u.LAST_LOGIN_AT, u.CREATED_AT
              FROM APP_USER u
              JOIN APP_ROLE r ON r.ROLE_CODE = u.ROLE_CODE
             ORDER BY u.USERNAME;
        RETURN c;
    END LIST_USERS;

    FUNCTION MODEL_VERSIONS RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT m.MODEL_ID, m.VERSION_LABEL, m.ALGORITHM, m.TRAINED_AT, m.TRAINING_ROWS,
                   m.MAE, m.RMSE, m.R2, m.ARTIFACT_PATH, m.IS_ACTIVE, m.NOTES, m.CREATED_BY,
                   (SELECT COUNT(*) FROM MODEL_FEATURE f WHERE f.MODEL_ID = m.MODEL_ID)    AS FEATURE_COUNT,
                   (SELECT COUNT(*) FROM YIELD_PREDICTION p WHERE p.MODEL_ID = m.MODEL_ID) AS PREDICTIONS
              FROM MODEL_VERSION m
             ORDER BY m.MODEL_ID DESC;
        RETURN c;
    END MODEL_VERSIONS;

    FUNCTION PREDICTION_HISTORY (p_limit IN NUMBER DEFAULT 50) RETURN SYS_REFCURSOR IS
        c         SYS_REFCURSOR;
        v_user_id NUMBER;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_user_id := AGRI_SEC_PKG.ACTOR_USER_ID;
        OPEN c FOR
            SELECT * FROM (
                SELECT p.PREDICTION_ID, p.PREDICTION_DATE, c2.CROP_NAME, d.DISTRICT_NAME, p.SEASON_LETTER,
                       p.AREA_HA, p.SEED_TYPE_CODE, p.INORGANIC_FERTILIZER, p.ORGANIC_FERTILIZER, p.PESTICIDE, p.IRRIGATED,
                       p.PREDICTED_YIELD_KG_HA, p.PREDICTED_PRODUCTION_KG,
                       JSON_VALUE(p.INPUT_JSON, '$.range_kg_ha.low' RETURNING NUMBER)  AS LOW_KG_HA,
                       JSON_VALUE(p.INPUT_JSON, '$.range_kg_ha.high' RETURNING NUMBER) AS HIGH_KG_HA,
                       m.VERSION_LABEL AS MODEL_VERSION
                  FROM YIELD_PREDICTION p
                  JOIN CROP c2         ON c2.CROP_ID = p.CROP_ID
                  JOIN DISTRICT d      ON d.DISTRICT_ID = p.DISTRICT_ID
                  JOIN MODEL_VERSION m ON m.MODEL_ID = p.MODEL_ID
                 WHERE p.REQUESTED_BY = v_user_id
                 ORDER BY p.PREDICTION_DATE DESC)
             WHERE ROWNUM <= NVL(p_limit, 50);
        RETURN c;
    END PREDICTION_HISTORY;

END AGRI_DASH_PKG;
/

SHOW ERRORS PACKAGE BODY AGRI_DASH_PKG

GRANT EXECUTE ON AGRI_DASH_PKG TO AGRI_APP;

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'AGRI_DASH_PKG';
