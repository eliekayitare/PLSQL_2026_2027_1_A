-- =====================================================================
-- ColdChain Watch - Phase 6, Part B: Q3 (heat risk) and Q5 (prediction)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- THRESHOLDS (chosen from the real Open-Meteo data of the 4 districts)
--   Q3, one hour of the day : share of days where that hour is >= 25 C
--         HIGH >= 50 %   MEDIUM >= 20 %   LOW otherwise
--   Q5, predicted DAY MAXIMUM: HIGH >= 28 C   MEDIUM >= 25 C   LOW otherwise
--
-- Q5 METHODS (both predict the next day's MAXIMUM temperature of each district)
--   MOVING_AVG : average of the last 7 daily maximums
--   LINEAR_REG : straight line fitted on the last 30 daily maximums, extended 1 day
--   Each method is TESTED on the last 90 days (predict a day from the days before it,
--   compare with what really happened). MAE = average error in degrees C; smaller = better.
-- =====================================================================

-- ---------- Q3: which districts and peak hours carry the highest heat risk? ----------
CREATE OR REPLACE VIEW v_q3_district_hour_heat AS
SELECT d.district_name,
       TO_NUMBER(TO_CHAR(w.obs_time, 'HH24'))                       AS hour_of_day,
       ROUND(AVG(w.temp_c), 1)                                      AS avg_temp_c,
       MAX(w.temp_c)                                                AS max_temp_c,
       ROUND(100 * AVG(CASE WHEN w.temp_c >= 25 THEN 1 ELSE 0 END), 1) AS pct_days_25c_plus,
       CASE WHEN 100 * AVG(CASE WHEN w.temp_c >= 25 THEN 1 ELSE 0 END) >= 50 THEN 'HIGH'
            WHEN 100 * AVG(CASE WHEN w.temp_c >= 25 THEN 1 ELSE 0 END) >= 20 THEN 'MEDIUM'
            ELSE 'LOW' END                                          AS heat_risk,
       RANK() OVER (ORDER BY AVG(w.temp_c) DESC)                    AS heat_rank
FROM   district_weather w
JOIN   districts d ON d.district_id = w.district_id
GROUP  BY d.district_name, TO_NUMBER(TO_CHAR(w.obs_time, 'HH24'));

-- ---------- Q5: the prediction package ----------
CREATE OR REPLACE PACKAGE pkg_predict AS
  c_high   CONSTANT NUMBER := 28;
  c_medium CONSTANT NUMBER := 25;

  FUNCTION risk_level (p_temp IN NUMBER) RETURN VARCHAR2;

  -- Tests both methods, predicts the day after the last weather day, stores everything.
  -- Only an active ADMIN. Safe to run again (it replaces the old results).
  PROCEDURE run_predictions (p_user_id IN NUMBER);
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS

  c_test_days CONSTANT PLS_INTEGER := 90;

  FUNCTION risk_level (p_temp IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_temp >= c_high   THEN 'HIGH'
                WHEN p_temp >= c_medium THEN 'MEDIUM'
                ELSE 'LOW' END;
  END risk_level;

  PROCEDURE run_predictions (p_user_id IN NUMBER) IS
    v_last DATE;
  BEGIN
    pkg_security.check_access(p_user_id, 'ADMIN');

    SELECT MAX(TRUNC(obs_time)) INTO v_last FROM district_weather;

    DELETE FROM weather_predictions;
    DELETE FROM prediction_eval;

    -- 1. TEST both methods on the last 90 days
    INSERT INTO prediction_eval (district_id, method, test_days, mae_c)
    WITH daily AS (
      SELECT district_id, TRUNC(obs_time) AS day, MAX(temp_c) AS day_max
      FROM   district_weather
      GROUP  BY district_id, TRUNC(obs_time)
    ),
    pred AS (
      SELECT district_id, day, day_max,
             AVG(day_max) OVER (PARTITION BY district_id ORDER BY day
                                ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING)             AS ma_pred,
             REGR_INTERCEPT(day_max, day - DATE '2024-01-01')
                OVER (PARTITION BY district_id ORDER BY day
                      ROWS BETWEEN 30 PRECEDING AND 1 PRECEDING)
             + REGR_SLOPE(day_max, day - DATE '2024-01-01')
                OVER (PARTITION BY district_id ORDER BY day
                      ROWS BETWEEN 30 PRECEDING AND 1 PRECEDING) * (day - DATE '2024-01-01') AS lr_pred
      FROM   daily
    )
    SELECT district_id, 'MOVING_AVG', COUNT(*), ROUND(AVG(ABS(day_max - ma_pred)), 3)
    FROM   pred WHERE day > v_last - c_test_days GROUP BY district_id
    UNION ALL
    SELECT district_id, 'LINEAR_REG', COUNT(*), ROUND(AVG(ABS(day_max - lr_pred)), 3)
    FROM   pred WHERE day > v_last - c_test_days GROUP BY district_id;

    -- 2. PREDICT the next day with both methods
    INSERT INTO weather_predictions (district_id, target_date, method, predicted_temp_c, risk_level)
    WITH daily AS (
      SELECT district_id, TRUNC(obs_time) AS day, MAX(temp_c) AS day_max
      FROM   district_weather
      GROUP  BY district_id, TRUNC(obs_time)
    ),
    ma AS (
      SELECT district_id, ROUND(AVG(day_max), 2) AS p
      FROM   daily WHERE day > v_last - 7 GROUP BY district_id
    ),
    lr AS (
      SELECT district_id,
             ROUND(REGR_INTERCEPT(day_max, day - DATE '2024-01-01')
                   + REGR_SLOPE(day_max, day - DATE '2024-01-01') * (v_last + 1 - DATE '2024-01-01'), 2) AS p
      FROM   daily WHERE day > v_last - 30 GROUP BY district_id
    )
    SELECT district_id, v_last + 1, 'MOVING_AVG', p,
           CASE WHEN p >= c_high THEN 'HIGH' WHEN p >= c_medium THEN 'MEDIUM' ELSE 'LOW' END
    FROM   ma
    UNION ALL
    SELECT district_id, v_last + 1, 'LINEAR_REG', p,
           CASE WHEN p >= c_high THEN 'HIGH' WHEN p >= c_medium THEN 'MEDIUM' ELSE 'LOW' END
    FROM   lr;

    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (p_user_id, 'RUN_PREDICTIONS', 'WEATHER_PREDICTIONS', NULL, NULL,
            'predicted day ' || TO_CHAR(v_last + 1, 'YYYY-MM-DD'));

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Predictions made for ' || TO_CHAR(v_last + 1, 'DD-MON-YYYY') ||
                         ' (tested on the last ' || c_test_days || ' days).');
  END run_predictions;

END pkg_predict;
/

-- both methods side by side, and which one is better for each district
CREATE OR REPLACE VIEW v_q5_next_day_prediction AS
SELECT d.district_name,
       p.target_date,
       p.method,
       p.predicted_temp_c,
       p.risk_level,
       e.mae_c,
       CASE WHEN e.mae_c = MIN(e.mae_c) OVER (PARTITION BY p.district_id) THEN 'Y' ELSE 'N' END AS is_best_method
FROM   weather_predictions p
JOIN   prediction_eval e ON e.district_id = p.district_id AND e.method = p.method
JOIN   districts d       ON d.district_id = p.district_id;

-- WHERE THE PREDICTION IS USED: transport advice per district, from the better method
CREATE OR REPLACE VIEW v_transport_advice AS
SELECT district_name,
       target_date,
       method           AS best_method,
       predicted_temp_c,
       risk_level,
       CASE risk_level
         WHEN 'HIGH'   THEN 'Move produce before 08:00 or after 17:00; use extra ice and insulated trucks.'
         WHEN 'MEDIUM' THEN 'Avoid departures between 11:00 and 15:00; check temperatures every hour.'
         ELSE               'Normal transport. Keep the hourly readings.'
       END              AS advice
FROM   v_q5_next_day_prediction
WHERE  is_best_method = 'Y';
