-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 07_analysis.sql : answers to the 5 questions, prediction (2 methods),
--                   and the early-warning feature built on the prediction
-- Run AFTER 05_security_rules.sql. Run with F5. Safe to run again.
--
-- THE 5 QUESTIONS
--   Q1  Which cities generate the most waste?
--   Q2  How are waste and recycling changing over the years?
--   Q3  Which waste types are recycled the most and the least?
--   Q4  Do bigger (Metro) cities manage waste better than small ones?
--   Q5  What is linked to a higher recycling rate? (segregation, budget...)
-- PREDICTION: average daily waste per record in 2027, two methods
--   (linear trend vs 3-year moving average), judged on years 2024-2026.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 1. Views used for the answers
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_city_year AS
SELECT w.city_id, c.city_name, c.state_name, c.city_category, w.record_year,
       ROUND(AVG(w.daily_waste_tons), 2)       AS avg_daily_tons,
       ROUND(AVG(w.recycling_rate_pct), 2)     AS avg_recycling_pct,
       ROUND(AVG(w.landfill_remaining_pct), 1) AS avg_landfill_remaining
FROM waste_records w JOIN cities c ON c.city_id = w.city_id
GROUP BY w.city_id, c.city_name, c.state_name, c.city_category, w.record_year;

CREATE OR REPLACE VIEW v_yearly_avg AS
SELECT record_year,
       COUNT(*)                              AS records,
       ROUND(AVG(daily_waste_tons), 2)       AS avg_tons,
       ROUND(AVG(recycling_rate_pct), 2)     AS avg_recycling_pct,
       ROUND(AVG(landfill_dependency_pct), 2) AS avg_landfill_pct
FROM waste_records GROUP BY record_year;

CREATE OR REPLACE VIEW v_waste_type_summary AS
SELECT waste_type,
       COUNT(*)                               AS records,
       ROUND(AVG(daily_waste_tons), 2)        AS avg_daily_tons,
       ROUND(AVG(recycling_rate_pct), 1)      AS avg_recycling_pct,
       ROUND(AVG(composting_rate_pct), 1)     AS avg_composting_pct,
       ROUND(AVG(landfill_dependency_pct), 1) AS avg_landfill_pct
FROM waste_records GROUP BY waste_type;

CREATE OR REPLACE VIEW v_category_summary AS
SELECT c.city_category,
       COUNT(*)                                       AS records,
       ROUND(AVG(w.daily_waste_tons), 1)              AS avg_daily_tons,
       ROUND(AVG(w.recycling_rate_pct), 1)            AS avg_recycling_pct,
       ROUND(AVG(w.landfill_dependency_pct), 1)       AS avg_landfill_pct,
       ROUND(AVG(w.collection_efficiency_pct), 1)     AS avg_collection_eff_pct,
       ROUND(AVG(w.cost_per_ton_inr), 0)              AS avg_cost_per_ton_inr
FROM waste_records w JOIN cities c ON c.city_id = w.city_id
GROUP BY c.city_category;

CREATE OR REPLACE VIEW v_city_summary AS
SELECT c.city_name, c.state_name, c.city_category,
       COUNT(*)                                   AS records,
       ROUND(AVG(w.daily_waste_tons), 1)          AS avg_daily_tons,
       ROUND(AVG(w.recycling_rate_pct), 1)        AS avg_recycling_pct,
       ROUND(AVG(w.landfill_dependency_pct), 1)   AS avg_landfill_pct,
       ROUND(AVG(w.landfill_remaining_pct), 1)    AS avg_landfill_remaining
FROM waste_records w JOIN cities c ON c.city_id = w.city_id
GROUP BY c.city_name, c.state_name, c.city_category;

-- ---------------------------------------------------------------------
-- 2. ANSWERS to the 5 questions
-- ---------------------------------------------------------------------
PROMPT
PROMPT ===== Q1: the 10 cities with the most waste (average daily tons per record) =====
SELECT * FROM (SELECT city_name, state_name, city_category, avg_daily_tons
               FROM v_city_summary ORDER BY avg_daily_tons DESC)
WHERE ROWNUM <= 10;

PROMPT
PROMPT ===== Q2: waste and recycling by year =====
SELECT record_year, avg_tons, avg_recycling_pct, avg_landfill_pct FROM v_yearly_avg ORDER BY record_year;

PROMPT
PROMPT ===== Q3: recycling rate by waste type (lowest to highest) =====
SELECT waste_type, avg_recycling_pct, avg_composting_pct, avg_landfill_pct
FROM v_waste_type_summary ORDER BY avg_recycling_pct;

PROMPT
PROMPT ===== Q4: Metro vs smaller cities =====
SELECT city_category, avg_daily_tons, avg_recycling_pct, avg_landfill_pct,
       avg_collection_eff_pct, avg_cost_per_ton_inr
FROM v_category_summary ORDER BY city_category;

PROMPT
PROMPT ===== Q5: what moves with the recycling rate (correlation, -1 to +1) =====
SELECT 'Segregation rate'         AS factor, ROUND(CORR(recycling_rate_pct, segregation_rate_pct), 2)      AS correlation FROM waste_records
UNION ALL SELECT 'Cost per ton',              ROUND(CORR(recycling_rate_pct, cost_per_ton_inr), 2)           FROM waste_records
UNION ALL SELECT 'Municipal efficiency score',ROUND(CORR(recycling_rate_pct, municipal_efficiency_score), 2) FROM waste_records
UNION ALL SELECT 'Awareness campaigns',       ROUND(CORR(recycling_rate_pct, awareness_campaigns), 2)        FROM waste_records
UNION ALL SELECT 'Smart bins',                ROUND(CORR(recycling_rate_pct, smart_bins_count), 2)           FROM waste_records
UNION ALL SELECT 'Landfill dependency',       ROUND(CORR(recycling_rate_pct, landfill_dependency_pct), 2)    FROM waste_records
ORDER BY 2 DESC;

-- ---------------------------------------------------------------------
-- 3. PREDICTION: two methods, tested on years the methods have NOT seen
--    Train on 2015-2023, test on 2024-2026.
--    Method A: linear trend (REGR_SLOPE / REGR_INTERCEPT)
--    Method B: average of the last 3 training years (2021-2023)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_backtest AS
WITH train AS (SELECT record_year, avg_tons FROM v_yearly_avg WHERE record_year BETWEEN 2015 AND 2023),
     reg   AS (SELECT REGR_SLOPE(avg_tons, record_year) AS s,
                      REGR_INTERCEPT(avg_tons, record_year) AS i FROM train),
     ma    AS (SELECT AVG(avg_tons) AS m FROM train WHERE record_year BETWEEN 2021 AND 2023),
     test  AS (SELECT record_year, avg_tons FROM v_yearly_avg WHERE record_year BETWEEN 2024 AND 2026)
SELECT t.record_year,
       t.avg_tons                           AS actual,
       ROUND(reg.i + reg.s * t.record_year, 2) AS linear_pred,
       ROUND(ma.m, 2)                       AS moving_avg_pred
FROM test t CROSS JOIN reg CROSS JOIN ma;

CREATE OR REPLACE VIEW v_method_comparison AS
SELECT 'Linear trend' AS method,
       ROUND(AVG(ABS(actual - linear_pred)), 2)                    AS mae_tons,
       ROUND(AVG(ABS(actual - linear_pred) / actual) * 100, 2)     AS mape_pct
FROM v_backtest
UNION ALL
SELECT '3-year moving average',
       ROUND(AVG(ABS(actual - moving_avg_pred)), 2),
       ROUND(AVG(ABS(actual - moving_avg_pred) / actual) * 100, 2)
FROM v_backtest;

-- forecast for 2027 with both methods, trained on ALL years (2015-2026)
CREATE OR REPLACE VIEW v_forecast_2027 AS
WITH reg AS (SELECT REGR_SLOPE(avg_tons, record_year) AS s,
                    REGR_INTERCEPT(avg_tons, record_year) AS i FROM v_yearly_avg),
     ma  AS (SELECT AVG(avg_tons) AS m FROM v_yearly_avg WHERE record_year BETWEEN 2024 AND 2026)
SELECT 2027 AS forecast_year,
       ROUND(reg.i + reg.s * 2027, 2) AS linear_forecast,
       ROUND(ma.m, 2)                 AS moving_avg_forecast
FROM reg CROSS JOIN ma;

PROMPT
PROMPT ===== PREDICTION: test on 2024-2026 (years the methods have not seen) =====
SELECT * FROM v_backtest ORDER BY record_year;
SELECT * FROM v_method_comparison ORDER BY mae_tons;
PROMPT ===== PREDICTION: average daily tons per record in 2027 =====
SELECT * FROM v_forecast_2027;

-- ---------------------------------------------------------------------
-- 4. The prediction is USED by the system: city early warnings
--    Each city gets a linear trend; a warning is created when
--      growth to 2027 is 25% or more   -> HIGH_GROWTH
--      landfill remaining is 40% or less -> LANDFILL_LOW
--    CRITICAL = fast growth AND landfill remaining 45% or less.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_city_forecast AS
SELECT c.city_id, c.city_name, c.state_name,
       ROUND(f.intercept + f.slope * 2027, 2) AS predicted_2027,
       l.avg_daily_tons                       AS tons_2026,
       l.avg_landfill_remaining               AS remaining_pct_2026,
       ROUND((f.intercept + f.slope * 2027 - l.avg_daily_tons) / l.avg_daily_tons * 100, 1) AS growth_pct
FROM (SELECT city_id,
             REGR_SLOPE(avg_daily_tons, record_year)     AS slope,
             REGR_INTERCEPT(avg_daily_tons, record_year) AS intercept
      FROM v_city_year GROUP BY city_id) f
JOIN v_city_year l ON l.city_id = f.city_id AND l.record_year = 2026
JOIN cities c      ON c.city_id = f.city_id;

BEGIN
  EXECUTE IMMEDIATE 'CREATE TABLE city_warnings (
    warning_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    city_id         NUMBER NOT NULL,
    warning_level   VARCHAR2(10) NOT NULL,
    reason          VARCHAR2(200) NOT NULL,
    predicted_2027  NUMBER(12,2),
    growth_pct      NUMBER(6,1),
    remaining_pct   NUMBER(5,1),
    created_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT fk_warn_city FOREIGN KEY (city_id) REFERENCES cities(city_id),
    CONSTRAINT ck_warn_level CHECK (warning_level IN (''CRITICAL'',''HIGH''))
  )';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -955 THEN RAISE; END IF;   -- ignore "table already exists"
END;
/

CREATE OR REPLACE PACKAGE pkg_analytics AS
  PROCEDURE refresh_city_warnings(p_user IN VARCHAR2);
  PROCEDURE show_warnings(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 10);
  PROCEDURE show_forecast(p_user IN VARCHAR2);
END pkg_analytics;
/

CREATE OR REPLACE PACKAGE BODY pkg_analytics AS

  PROCEDURE refresh_city_warnings(p_user IN VARCHAR2) IS
    v_n PLS_INTEGER;
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORTS');
    DELETE FROM city_warnings;
    INSERT INTO city_warnings (city_id, warning_level, reason, predicted_2027, growth_pct, remaining_pct)
    SELECT city_id,
           CASE WHEN growth_pct >= 25 AND remaining_pct_2026 <= 45 THEN 'CRITICAL' ELSE 'HIGH' END,
           CASE WHEN growth_pct >= 25 AND remaining_pct_2026 <= 40 THEN 'Waste growing fast AND landfill almost full'
                WHEN growth_pct >= 25 AND remaining_pct_2026 <= 45 THEN 'Waste growing fast AND landfill running low'
                WHEN growth_pct >= 25 THEN 'Waste expected to grow fast'
                ELSE 'Landfill capacity running low' END,
           predicted_2027, growth_pct, remaining_pct_2026
    FROM v_city_forecast
    WHERE growth_pct >= 25 OR remaining_pct_2026 <= 40;
    v_n := SQL%ROWCOUNT;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Early warnings refreshed: ' || v_n || ' cities flagged.');
  END refresh_city_warnings;

  PROCEDURE show_warnings(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 10) IS
    CURSOR c IS
      SELECT ci.city_name, ci.state_name, w.warning_level, w.reason,
             w.predicted_2027, w.growth_pct, w.remaining_pct
      FROM city_warnings w JOIN cities ci ON ci.city_id = w.city_id
      ORDER BY DECODE(w.warning_level, 'CRITICAL', 1, 2), w.growth_pct DESC;
    v_n PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORTS');
    DBMS_OUTPUT.PUT_LINE('=========== CITY EARLY WARNINGS (top ' || p_rows || ') ===========');
    FOR r IN c LOOP
      EXIT WHEN v_n >= p_rows;
      v_n := v_n + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.warning_level, 9) || RPAD(r.city_name, 20) ||
        'forecast 2027: ' || LPAD(TO_CHAR(r.predicted_2027), 7) || ' t/day | growth ' ||
        LPAD(TO_CHAR(r.growth_pct), 5) || '% | landfill left ' || r.remaining_pct || '% | ' || r.reason);
    END LOOP;
    IF v_n = 0 THEN DBMS_OUTPUT.PUT_LINE('No warnings. Run refresh_city_warnings first.'); END IF;
  END show_warnings;

  PROCEDURE show_forecast(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORTS');
    DBMS_OUTPUT.PUT_LINE('=========== FORECAST: average daily waste per record ===========');
    FOR r IN (SELECT * FROM v_method_comparison ORDER BY mae_tons) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.method, 24) || 'test error (MAE) ' || r.mae_tons ||
                           ' t, (MAPE) ' || r.mape_pct || '%');
    END LOOP;
    FOR r IN (SELECT * FROM v_forecast_2027) LOOP
      DBMS_OUTPUT.PUT_LINE('2027 forecast: moving average ' || r.moving_avg_forecast ||
                           ' t/day (more accurate in the test), linear trend ' || r.linear_forecast ||
                           ' t/day (upper scenario).');
    END LOOP;
  END show_forecast;
END pkg_analytics;
/
SHOW ERRORS

-- run the warning feature as the operator
BEGIN
  pkg_analytics.show_forecast('operator_aline');
  pkg_analytics.refresh_city_warnings('operator_aline');
  pkg_analytics.show_warnings('operator_aline', 10);
END;
/

-- check: nothing should be invalid (expect no rows)
SELECT object_name, object_type FROM user_objects WHERE status = 'INVALID';
