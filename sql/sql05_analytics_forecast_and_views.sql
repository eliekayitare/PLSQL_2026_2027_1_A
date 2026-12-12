--------------------------------------------------------------------------------
-- Script: 05_analytics_forecast_and_views.sql
-- System: Health Pulse Rwanda (Malaria & Vector-Borne Outbreak Early Warning)
-- Purpose: Read-only SQL views for the 6 proposal questions + AI Q&A layer,
--          plus cursors, functions & two-method 4-week forecast package.
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

--------------------------------------------------------------------------------
-- 1. READ-ONLY SQL VIEWS FOR ANALYTICS & "ASK YOUR SYSTEM" AI LAYER
--------------------------------------------------------------------------------

-- Q1 View: District & Provincial Incidence (per 1,000 population) & Rankings
CREATE OR REPLACE VIEW v_q1_district_provincial_incidence AS
WITH dist_cases AS (
    SELECT d.district_id,
           d.district_name,
           p.province_id,
           p.province_name,
           d.population,
           NVL(SUM(ws.confirmed_cases), 0) AS total_confirmed_cases,
           NVL(SUM(ws.suspected_cases), 0) AS total_suspected_cases,
           ROUND(
               CASE WHEN d.population > 0
                    THEN (NVL(SUM(ws.confirmed_cases), 0) / d.population) * 1000
                    ELSE 0 END,
               2
           ) AS incidence_per_1000
    FROM districts d
    JOIN provinces p ON d.province_id = p.province_id
    LEFT JOIN weekly_surveillance ws ON d.district_id = ws.district_id
    GROUP BY d.district_id, d.district_name, p.province_id, p.province_name, d.population
)
SELECT district_id,
       district_name,
       province_id,
       province_name,
       population,
       total_suspected_cases,
       total_confirmed_cases,
       incidence_per_1000,
       DENSE_RANK() OVER (ORDER BY incidence_per_1000 DESC, total_confirmed_cases DESC) AS national_incidence_rank,
       SUM(total_confirmed_cases) OVER (PARTITION BY province_id) AS province_total_cases,
       ROUND(
           CASE WHEN SUM(population) OVER (PARTITION BY province_id) > 0
                THEN (SUM(total_confirmed_cases) OVER (PARTITION BY province_id) /
                      SUM(population) OVER (PARTITION BY province_id)) * 1000
                ELSE 0 END,
           2
       ) AS province_incidence_per_1000
FROM dist_cases;
/

-- Q2 View: Monthly & Climate-Bucket Comparison Against Confirmed Cases per District
CREATE OR REPLACE VIEW v_q2_climate_seasonality_impact AS
WITH daily_buckets AS (
    SELECT district_id,
           EXTRACT(YEAR  FROM obs_date) AS obs_year,
           EXTRACT(MONTH FROM obs_date) AS obs_month,
           temp_mean_c,
           precipitation_mm,
           humidity_pct,
           CASE
               WHEN temp_mean_c BETWEEN 20 AND 30 AND humidity_pct >= 60 THEN 'OPTIMAL_VECTOR_20_30C_H60P'
               WHEN temp_mean_c > 30 THEN 'HOT_GT_30C'
               WHEN temp_mean_c < 20 THEN 'COOL_LT_20C'
               ELSE 'MODERATE_LOW_HUMIDITY'
           END AS climate_bucket
    FROM daily_climate
),
bucket_counts AS (
    SELECT district_id,
           obs_year,
           obs_month,
           climate_bucket,
           COUNT(*) AS bucket_days,
           ROW_NUMBER() OVER (
               PARTITION BY district_id, obs_year, obs_month
               ORDER BY COUNT(*) DESC, climate_bucket
           ) AS rn
    FROM daily_buckets
    GROUP BY district_id, obs_year, obs_month, climate_bucket
),
dominant_bucket AS (
    SELECT district_id,
           obs_year,
           obs_month,
           climate_bucket AS dominant_climate_bucket
    FROM bucket_counts
    WHERE rn = 1
),
monthly_clim AS (
    SELECT db.district_id,
           db.obs_year,
           db.obs_month,
           ROUND(AVG(db.temp_mean_c), 2) AS avg_temp_c,
           ROUND(AVG(db.humidity_pct), 2) AS avg_humidity_pct,
           ROUND(SUM(db.precipitation_mm), 2) AS total_precip_mm,
           COUNT(CASE WHEN db.climate_bucket = 'OPTIMAL_VECTOR_20_30C_H60P' THEN 1 END) AS optimal_days,
           MAX(dom.dominant_climate_bucket) AS dominant_climate_bucket
    FROM daily_buckets db
    LEFT JOIN dominant_bucket dom
           ON db.district_id = dom.district_id
          AND db.obs_year    = dom.obs_year
          AND db.obs_month   = dom.obs_month
    GROUP BY db.district_id, db.obs_year, db.obs_month
),
monthly_surv AS (
    SELECT district_id,
           EXTRACT(YEAR  FROM report_date) AS rep_year,
           EXTRACT(MONTH FROM report_date) AS rep_month,
           SUM(suspected_cases) AS suspected_cases,
           SUM(confirmed_cases) AS confirmed_cases,
           ROUND(AVG(positivity_rate), 2) AS avg_positivity_pct
    FROM weekly_surveillance
    GROUP BY district_id, EXTRACT(YEAR FROM report_date), EXTRACT(MONTH FROM report_date)
)
SELECT d.district_name,
       p.province_name,
       NVL(mc.obs_year, ms.rep_year)   AS yr,
       NVL(mc.obs_month, ms.rep_month) AS mo,
       mc.avg_temp_c,
       mc.avg_humidity_pct,
       mc.total_precip_mm,
       mc.optimal_days,
       mc.dominant_climate_bucket,
       NVL(ms.suspected_cases, 0) AS suspected_cases,
       NVL(ms.confirmed_cases, 0) AS confirmed_cases,
       ms.avg_positivity_pct
FROM districts d
JOIN provinces p ON d.province_id = p.province_id
LEFT JOIN monthly_clim mc ON d.district_id = mc.district_id
LEFT JOIN monthly_surv ms ON d.district_id = ms.district_id
                         AND NVL(mc.obs_year, ms.rep_year) = ms.rep_year
                         AND NVL(mc.obs_month, ms.rep_month) = ms.rep_month
WHERE NVL(mc.obs_year, ms.rep_year) IS NOT NULL;
/

-- Q3 View: Vector-Control Coverage Tiers vs. Incidence & Case Trends
CREATE OR REPLACE VIEW v_q3_vector_control_impact AS
WITH latest_vc AS (
    SELECT district_id,
           campaign_cycle,
           net_coverage_pct,
           irs_coverage_pct,
           ROUND((net_coverage_pct + irs_coverage_pct) / 2, 2) AS avg_vc_coverage_pct,
           CASE
               WHEN ROUND((net_coverage_pct + irs_coverage_pct) / 2, 2) >= 80 THEN 'HIGH_COVERAGE_80P'
               WHEN ROUND((net_coverage_pct + irs_coverage_pct) / 2, 2) >= 50 THEN 'MODERATE_COVERAGE_50_79P'
               ELSE 'LOW_COVERAGE_LT_50P'
           END AS coverage_tier,
           ROW_NUMBER() OVER (PARTITION BY district_id ORDER BY updated_at DESC, vc_id DESC) AS rn
    FROM vector_control_coverage
)
SELECT d.district_id,
       d.district_name,
       p.province_name,
       vc.campaign_cycle,
       vc.net_coverage_pct,
       vc.irs_coverage_pct,
       vc.avg_vc_coverage_pct,
       NVL(vc.coverage_tier, 'NO_DATA') AS coverage_tier,
       NVL(SUM(ws.confirmed_cases), 0) AS total_confirmed_cases,
       ROUND(
           CASE WHEN d.population > 0
                THEN (NVL(SUM(ws.confirmed_cases), 0) / d.population) * 1000
                ELSE 0 END,
           2
       ) AS incidence_per_1000
FROM districts d
JOIN provinces p ON d.province_id = p.province_id
LEFT JOIN latest_vc vc ON d.district_id = vc.district_id AND vc.rn = 1
LEFT JOIN weekly_surveillance ws ON d.district_id = ws.district_id
GROUP BY d.district_id, d.district_name, p.province_id, p.province_name, d.population,
         vc.campaign_cycle, vc.net_coverage_pct, vc.irs_coverage_pct,
         vc.avg_vc_coverage_pct, vc.coverage_tier;
/

-- Q4 View: Open / Unacknowledged Outbreak Warnings & Low ACT Stock Facilities
CREATE OR REPLACE VIEW v_q4_alerts_and_stock_risk AS
SELECT oa.alert_id,
       d.district_name,
       p.province_name,
       hf.facility_id,
       hf.facility_name,
       hf.facility_type,
       oa.alert_type,
       oa.alert_status,
       oa.triggered_at,
       ROUND(SYSDATE - oa.triggered_at, 1) AS days_open,
       CASE WHEN oa.acknowledged_at IS NULL THEN 'UNACKNOWLEDGED' ELSE 'ACKNOWLEDGED' END AS ack_state,
       oa.field_response_action,
       hf.act_stock_on_hand,
       hf.act_min_safety_stock,
       CASE WHEN hf.act_stock_on_hand <= hf.act_min_safety_stock THEN 'LOW_STOCK_RISK' ELSE 'OK' END AS stock_status,
       oa.alert_details
FROM outbreak_alerts oa
JOIN districts d ON oa.district_id = d.district_id
JOIN provinces p ON d.province_id = p.province_id
LEFT JOIN health_facilities hf ON oa.facility_id = hf.facility_id
WHERE oa.alert_status IN ('OPEN', 'ACKNOWLEDGED')
   OR hf.act_stock_on_hand <= hf.act_min_safety_stock;
/

-- Q5 View: Consecutive Breeding-Weather Days Prior to Surveillance Weeks
CREATE OR REPLACE VIEW v_q5_breeding_streaks_vs_cases AS
WITH fav_days AS (
    SELECT district_id,
           obs_date,
           CASE WHEN temp_mean_c BETWEEN 20 AND 30 AND humidity_pct >= 60 THEN 1 ELSE 0 END AS is_fav,
           SUM(CASE WHEN temp_mean_c BETWEEN 20 AND 30 AND humidity_pct >= 60 THEN 0 ELSE 1 END)
               OVER (PARTITION BY district_id ORDER BY obs_date) AS grp_id
    FROM daily_climate
),
streaks AS (
    SELECT district_id,
           obs_date,
           CASE WHEN is_fav = 1
                THEN COUNT(*) OVER (PARTITION BY district_id, grp_id ORDER BY obs_date ROWS UNBOUNDED PRECEDING)
                ELSE 0 END AS streak_days
    FROM fav_days
)
SELECT d.district_name,
       p.province_name,
       ws.epi_year,
       ws.epi_week,
       ws.report_date,
       ws.confirmed_cases,
       LAG(ws.confirmed_cases) OVER (PARTITION BY ws.district_id, ws.facility_id ORDER BY ws.report_date) AS prev_confirmed_cases,
       NVL(MAX(s.streak_days), 0) AS max_breeding_streak_prior_14d
FROM weekly_surveillance ws
JOIN districts d ON ws.district_id = d.district_id
JOIN provinces p ON d.province_id = p.province_id
LEFT JOIN streaks s ON ws.district_id = s.district_id
                   AND s.obs_date BETWEEN ws.report_date - 14 AND ws.report_date
GROUP BY d.district_name, p.province_name, ws.district_id, ws.facility_id,
         ws.epi_year, ws.epi_week, ws.report_date, ws.confirmed_cases;
/

-- Q6 View: Two-Method 4-Week Malaria Case & ACT Stock Forecast per District
CREATE OR REPLACE VIEW v_q6_four_week_forecast AS
WITH weekly_dist AS (
    SELECT district_id,
           epi_year,
           epi_week,
           MAX(report_date) AS week_end_date,
           SUM(confirmed_cases) AS wk_confirmed,
           ROW_NUMBER() OVER (PARTITION BY district_id ORDER BY epi_year DESC, epi_week DESC) AS wk_recency
    FROM weekly_surveillance
    GROUP BY district_id, epi_year, epi_week
),
recent_4w AS (
    SELECT district_id,
           AVG(wk_confirmed) AS avg_4w_cases,
           MAX(CASE WHEN wk_recency = 1 THEN wk_confirmed END) AS latest_wk_cases,
           MAX(CASE WHEN wk_recency = 4 THEN wk_confirmed END) AS oldest_4w_cases
    FROM weekly_dist
    WHERE wk_recency <= 4
    GROUP BY district_id
),
clim_factor AS (
    SELECT district_id,
           CASE
               WHEN COUNT(*) = 0 THEN 1.00
               WHEN (COUNT(CASE WHEN temp_mean_c BETWEEN 20 AND 30 AND humidity_pct >= 60 THEN 1 END) / COUNT(*)) >= 0.50
                    THEN 1.15
               ELSE 1.00
           END AS climate_multiplier
    FROM daily_climate
    WHERE obs_date >= (SELECT NVL(MAX(obs_date), SYSDATE) - 28 FROM daily_climate)
    GROUP BY district_id
),
stock_summary AS (
    SELECT district_id,
           SUM(act_stock_on_hand) AS total_act_stock,
           SUM(act_min_safety_stock) AS total_safety_stock
    FROM health_facilities
    WHERE is_active = 'Y'
    GROUP BY district_id
),
who_doses AS (
    SELECT NVL(AVG(CASE WHEN indicator_code = 'MALARIA_EST_INCIDENCE' THEN 1.2 END), 1.2) AS doses_per_case
    FROM who_indicators
)
SELECT d.district_id,
       d.district_name,
       p.province_name,
       ROUND(NVL(r4.avg_4w_cases, 0), 1) AS recent_weekly_avg_cases,
       ROUND(NVL(r4.avg_4w_cases, 0) * 4, 0) AS method_a_4wk_cases_ma,
       ROUND(
           GREATEST(
               0,
               (NVL(r4.avg_4w_cases, 0)
                + NVL((r4.latest_wk_cases - r4.oldest_4w_cases) / 3, 0))
               * NVL(cf.climate_multiplier, 1.0)
           ) * 4,
           0
       ) AS method_b_4wk_cases_adj,
       ROUND(NVL(r4.avg_4w_cases, 0) * 4 * wd.doses_per_case, 0) AS method_a_act_doses_needed,
       ROUND(
           GREATEST(
               0,
               (NVL(r4.avg_4w_cases, 0)
                + NVL((r4.latest_wk_cases - r4.oldest_4w_cases) / 3, 0))
               * NVL(cf.climate_multiplier, 1.0)
           ) * 4 * wd.doses_per_case,
           0
       ) AS method_b_act_doses_needed,
       NVL(ss.total_act_stock, 0) AS current_act_stock,
       CASE
           WHEN NVL(ss.total_act_stock, 0) <
                ROUND(
                    GREATEST(
                        0,
                        (NVL(r4.avg_4w_cases, 0)
                         + NVL((r4.latest_wk_cases - r4.oldest_4w_cases) / 3, 0))
                        * NVL(cf.climate_multiplier, 1.0)
                    ) * 4 * wd.doses_per_case,
                    0
                )
           THEN 'PROJECTED_STOCKOUT_RISK'
           ELSE 'STOCK_SUFFICIENT'
       END AS forecast_stock_status
FROM districts d
JOIN provinces p ON d.province_id = p.province_id
LEFT JOIN recent_4w r4 ON d.district_id = r4.district_id
LEFT JOIN clim_factor cf ON d.district_id = cf.district_id
LEFT JOIN stock_summary ss ON d.district_id = ss.district_id
CROSS JOIN who_doses wd;
/

--------------------------------------------------------------------------------
-- 2. ANALYTICS & FORECAST PACKAGE (CURSORS, FUNCTIONS & PROCEDURES)
--------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE analytics_forecast_pkg AS
    FUNCTION get_district_incidence (p_district_id IN NUMBER) RETURN NUMBER;

    PROCEDURE run_six_questions_summary (
        p_top_n IN NUMBER DEFAULT 5
    );

    PROCEDURE generate_four_week_forecast (
        p_raise_stock_alerts IN VARCHAR2 DEFAULT 'N'
    );
END analytics_forecast_pkg;
/

CREATE OR REPLACE PACKAGE BODY analytics_forecast_pkg AS

    FUNCTION get_district_incidence (p_district_id IN NUMBER) RETURN NUMBER IS
        v_inc NUMBER;
    BEGIN
        SELECT incidence_per_1000
        INTO v_inc
        FROM v_q1_district_provincial_incidence
        WHERE district_id = p_district_id;

        RETURN NVL(v_inc, 0);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END get_district_incidence;

    PROCEDURE run_six_questions_summary (p_top_n IN NUMBER DEFAULT 5) IS
        CURSOR c_q1 IS
            SELECT district_name, province_name, incidence_per_1000, national_incidence_rank
            FROM v_q1_district_provincial_incidence
            WHERE national_incidence_rank <= p_top_n
            ORDER BY national_incidence_rank;

        CURSOR c_q4 IS
            SELECT district_name, facility_name, alert_type, alert_status, ack_state, stock_status
            FROM v_q4_alerts_and_stock_risk
            WHERE ROWNUM <= p_top_n;

        CURSOR c_q6 IS
            SELECT district_name, method_a_4wk_cases_ma, method_b_4wk_cases_adj,
                   method_b_act_doses_needed, current_act_stock, forecast_stock_status
            FROM v_q6_four_week_forecast
            ORDER BY method_b_4wk_cases_adj DESC, district_name
            FETCH FIRST p_top_n ROWS ONLY;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Q1: TOP ' || p_top_n || ' DISTRICTS BY INCIDENCE (PER 1,000) ===');
        FOR r IN c_q1 LOOP
            DBMS_OUTPUT.PUT_LINE('  #' || r.national_incidence_rank || ' ' || r.district_name ||
                                 ' (' || r.province_name || '): ' || r.incidence_per_1000 || ' per 1,000');
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('=== Q4: OPEN ALERTS & STOCK RISKS (SAMPLE UP TO ' || p_top_n || ') ===');
        FOR r IN c_q4 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || r.district_name || ' | ' || NVL(r.facility_name, 'DISTRICT') ||
                                 ' | ' || r.alert_type || ' | ' || r.alert_status || ' (' || r.ack_state ||
                                 ') | Stock: ' || r.stock_status);
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('=== Q6: 4-WEEK FORECAST COMPARISON (METHOD A: MA vs METHOD B: TREND+CLIMATE) ===');
        FOR r IN c_q6 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || r.district_name || ': MA=' || r.method_a_4wk_cases_ma ||
                                 ' | Adj=' || r.method_b_4wk_cases_adj ||
                                 ' | NeedACT=' || r.method_b_act_doses_needed ||
                                 ' | Stock=' || r.current_act_stock ||
                                 ' [' || r.forecast_stock_status || ']');
        END LOOP;
    END run_six_questions_summary;

    PROCEDURE generate_four_week_forecast (p_raise_stock_alerts IN VARCHAR2 DEFAULT 'N') IS
        CURSOR c_fc IS
            SELECT district_id, district_name, method_a_4wk_cases_ma, method_b_4wk_cases_adj,
                   method_b_act_doses_needed, current_act_stock, forecast_stock_status
            FROM v_q6_four_week_forecast
            ORDER BY district_id;

        v_existing_open NUMBER;
    BEGIN
        FOR r IN c_fc LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.district_name, 14) ||
                ' | Method A (4w MA): ' || LPAD(r.method_a_4wk_cases_ma, 7) ||
                ' | Method B (Adj): ' || LPAD(r.method_b_4wk_cases_adj, 7) ||
                ' | ACT Needed: ' || LPAD(r.method_b_act_doses_needed, 7) ||
                ' | Stock: ' || LPAD(r.current_act_stock, 7) ||
                ' | ' || r.forecast_stock_status
            );

            IF UPPER(TRIM(p_raise_stock_alerts)) = 'Y' AND r.forecast_stock_status = 'PROJECTED_STOCKOUT_RISK' THEN
                SELECT COUNT(*)
                INTO v_existing_open
                FROM outbreak_alerts
                WHERE district_id = r.district_id
                  AND alert_type = 'LOW_STOCK_REORDER'
                  AND alert_status IN ('OPEN', 'ACKNOWLEDGED');

                IF v_existing_open = 0 THEN
                    INSERT INTO outbreak_alerts (
                        district_id, facility_id, alert_type, alert_status, alert_details
                    ) VALUES (
                        r.district_id,
                        NULL,
                        'LOW_STOCK_REORDER',
                        'OPEN',
                        '4-week forecast (Method B) projects ' || r.method_b_act_doses_needed ||
                        ' ACT doses needed vs ' || r.current_act_stock || ' current stock.'
                    );
                END IF;
            END IF;
        END LOOP;
    END generate_four_week_forecast;

END analytics_forecast_pkg;
/