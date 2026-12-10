-- =====================================================
-- Script 08: prediction of daily trips and revenue
-- Run as BIKESHARE after script 07. Press F5.
-- We compare TWO methods:
--   Method 1 "MOVING_AVG_7": the average of the last 7 days
--   Method 2 "LINEAR_TREND": a straight line through all the days
-- =====================================================

SET SERVEROUTPUT ON


-- ===== PART 1: DAILY TOTALS =====
CREATE OR REPLACE VIEW v_daily_trips AS
SELECT TRUNC(t.start_time) AS trip_date,
       COUNT(*) AS trips,
       SUM(f.amount) AS revenue
FROM trips t
JOIN fares f ON f.trip_id = t.trip_id
GROUP BY TRUNC(t.start_time);

SELECT * FROM v_daily_trips ORDER BY trip_date FETCH FIRST 10 ROWS ONLY;


-- ===== PART 2: TABLE FOR THE PREDICTIONS =====
CREATE SEQUENCE seq_forecast START WITH 1 INCREMENT BY 1;

CREATE TABLE demand_forecast (
    forecast_id        NUMBER PRIMARY KEY,
    forecast_date      DATE NOT NULL,
    predicted_trips    NUMBER(10,2) NOT NULL,
    predicted_revenue  NUMBER(12,2),
    method             VARCHAR2(30) NOT NULL,
    created_at         TIMESTAMP DEFAULT SYSTIMESTAMP
);


-- ===== PART 3: WHICH METHOD IS BETTER? (BACKTEST) =====
-- We pretend we are 14 days before the end of the data, predict those
-- 14 days with each method, and compare with what really happened.
-- The smaller the error (average difference in trips per day), the better.
-- Write the winner in your report.

SELECT ROUND(AVG(ABS(t.trips - m.avg7)), 1) AS error_moving_avg,
       ROUND(AVG(ABS(t.trips - (r.intercept + r.slope * (t.trip_date - r.first_date)))), 1) AS error_linear
FROM v_daily_trips t,
     -- Method 1: average of the 7 days before the test period
     (SELECT AVG(trips) AS avg7
      FROM v_daily_trips
      WHERE trip_date >  (SELECT MAX(trip_date) FROM v_daily_trips) - 21
        AND trip_date <= (SELECT MAX(trip_date) FROM v_daily_trips) - 14) m,
     -- Method 2: a straight line using only the days before the test period
     (SELECT REGR_SLOPE(trips, trip_date - first_d)     AS slope,
             REGR_INTERCEPT(trips, trip_date - first_d) AS intercept,
             MIN(first_d)                               AS first_date
      FROM (SELECT trip_date, trips, MIN(trip_date) OVER () AS first_d
            FROM v_daily_trips
            WHERE trip_date <= (SELECT MAX(trip_date) FROM v_daily_trips) - 14)) r
WHERE t.trip_date > (SELECT MAX(trip_date) FROM v_daily_trips) - 14;


-- ===== PART 4: PREDICT THE NEXT DAYS =====
CREATE OR REPLACE PROCEDURE predict_next_days (p_days NUMBER DEFAULT 7) IS
    v_first      DATE;
    v_last       DATE;
    v_slope      NUMBER;
    v_intercept  NUMBER;
    v_avg7       NUMBER;
    v_avg_fare   NUMBER;
    v_day        DATE;
    v_trend      NUMBER;
BEGIN
    SELECT MIN(trip_date), MAX(trip_date) INTO v_first, v_last FROM v_daily_trips;

    -- the straight line through all days
    SELECT REGR_SLOPE(trips, trip_date - v_first),
           REGR_INTERCEPT(trips, trip_date - v_first)
    INTO v_slope, v_intercept
    FROM v_daily_trips;

    -- average trips per day over the last 7 days, and average fare per trip
    SELECT AVG(trips) INTO v_avg7
    FROM v_daily_trips
    WHERE trip_date > v_last - 7;

    SELECT SUM(revenue) / SUM(trips) INTO v_avg_fare
    FROM v_daily_trips
    WHERE trip_date > v_last - 7;

    DELETE FROM demand_forecast;

    FOR d IN 1 .. p_days LOOP
        v_day   := v_last + d;
        v_trend := v_intercept + v_slope * (v_day - v_first);

        INSERT INTO demand_forecast (forecast_id, forecast_date, predicted_trips, predicted_revenue, method)
        VALUES (seq_forecast.NEXTVAL, v_day, ROUND(v_avg7, 2), ROUND(v_avg7 * v_avg_fare, 2), 'MOVING_AVG_7');

        INSERT INTO demand_forecast (forecast_id, forecast_date, predicted_trips, predicted_revenue, method)
        VALUES (seq_forecast.NEXTVAL, v_day, ROUND(v_trend, 2), ROUND(v_trend * v_avg_fare, 2), 'LINEAR_TREND');
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Predictions saved for ' || p_days || ' days after ' || TO_CHAR(v_last, 'YYYY-MM-DD'));
END;
/

BEGIN
    predict_next_days(7);
END;
/

SELECT forecast_date, method, predicted_trips, predicted_revenue
FROM demand_forecast
ORDER BY forecast_date, method;


-- ===== PART 5: USE THE PREDICTION TO WARN USERS =====
-- If the prediction for the next day is more than 20% above the normal
-- daily average, print a warning for the station managers.

CREATE OR REPLACE PROCEDURE demand_warning IS
    v_normal    NUMBER;
    v_tomorrow  NUMBER;
    v_date      DATE;
BEGIN
    SELECT AVG(trips) INTO v_normal FROM v_daily_trips;

    SELECT MIN(forecast_date) INTO v_date FROM demand_forecast;

    SELECT predicted_trips INTO v_tomorrow
    FROM demand_forecast
    WHERE forecast_date = v_date AND method = 'MOVING_AVG_7';

    IF v_tomorrow > v_normal * 1.2 THEN
        DBMS_OUTPUT.PUT_LINE('WARNING: high demand expected on ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
                             ': about ' || ROUND(v_tomorrow) || ' trips (normal day: ' || ROUND(v_normal) || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Demand on ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
                             ' is expected to be normal: about ' || ROUND(v_tomorrow) || ' trips');
    END IF;
END;
/

BEGIN
    demand_warning;
END;
/
