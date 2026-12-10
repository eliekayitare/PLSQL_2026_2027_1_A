-- =====================================================
-- Script 13: compare the two prediction methods and USE the better one
-- Run as BIKESHARE after script 12. Press F5.
-- =====================================================

SET SERVEROUTPUT ON

-- A table that keeps the error of each method
CREATE SEQUENCE seq_pred_eval START WITH 1 INCREMENT BY 1;

CREATE TABLE prediction_eval (
    eval_id       NUMBER CONSTRAINT pk_prediction_eval PRIMARY KEY,
    method        VARCHAR2(30) NOT NULL,
    test_days     NUMBER NOT NULL,
    mae_trips     NUMBER(10,2) NOT NULL,   -- average error in trips per day (smaller = better)
    evaluated_at  TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- We pretend we are p_test_days before the end of the data, predict those
-- days with each method, and measure the average error (MAE).
CREATE OR REPLACE PROCEDURE evaluate_methods (p_test_days NUMBER DEFAULT 14) IS
    v_first      DATE;
    v_last       DATE;
    v_cut        DATE;
    v_avg7       NUMBER;
    v_slope      NUMBER;
    v_intercept  NUMBER;
    v_err_avg    NUMBER;
    v_err_line   NUMBER;
BEGIN
    SELECT MIN(trip_date), MAX(trip_date) INTO v_first, v_last FROM v_daily_trips;
    v_cut := v_last - p_test_days;

    -- method 1: average of the 7 days before the test period
    SELECT AVG(trips) INTO v_avg7
    FROM v_daily_trips
    WHERE trip_date > v_cut - 7 AND trip_date <= v_cut;

    -- method 2: a straight line through the days before the test period
    SELECT REGR_SLOPE(trips, trip_date - v_first),
           REGR_INTERCEPT(trips, trip_date - v_first)
    INTO v_slope, v_intercept
    FROM v_daily_trips
    WHERE trip_date <= v_cut;

    -- the error of each method on the test days
    SELECT AVG(ABS(trips - v_avg7)),
           AVG(ABS(trips - (v_intercept + v_slope * (trip_date - v_first))))
    INTO v_err_avg, v_err_line
    FROM v_daily_trips
    WHERE trip_date > v_cut;

    DELETE FROM prediction_eval;
    INSERT INTO prediction_eval (eval_id, method, test_days, mae_trips)
    VALUES (seq_pred_eval.NEXTVAL, 'MOVING_AVG_7', p_test_days, ROUND(v_err_avg, 2));
    INSERT INTO prediction_eval (eval_id, method, test_days, mae_trips)
    VALUES (seq_pred_eval.NEXTVAL, 'LINEAR_TREND', p_test_days, ROUND(v_err_line, 2));
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('MOVING_AVG_7 error: ' || ROUND(v_err_avg, 1) || ' trips per day');
    DBMS_OUTPUT.PUT_LINE('LINEAR_TREND error: ' || ROUND(v_err_line, 1) || ' trips per day');
END;
/

-- The warning now uses the method with the SMALLER error
CREATE OR REPLACE PROCEDURE demand_warning IS
    v_method    VARCHAR2(30);
    v_normal    NUMBER;
    v_next      NUMBER;
    v_date      DATE;
BEGIN
    SELECT method INTO v_method
    FROM prediction_eval
    ORDER BY mae_trips
    FETCH FIRST 1 ROWS ONLY;

    SELECT AVG(trips) INTO v_normal FROM v_daily_trips;

    SELECT MIN(forecast_date) INTO v_date FROM demand_forecast;

    SELECT predicted_trips INTO v_next
    FROM demand_forecast
    WHERE forecast_date = v_date AND method = v_method;

    IF v_next > v_normal * pkg_rules.c_high_demand_percent / 100 THEN
        DBMS_OUTPUT.PUT_LINE('WARNING: high demand expected on ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
                             ': about ' || ROUND(v_next) || ' trips (normal day: ' ||
                             ROUND(v_normal) || '). Method used: ' || v_method);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Demand on ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
                             ' is expected to be normal: about ' || ROUND(v_next) ||
                             ' trips. Method used: ' || v_method);
    END IF;
END;
/

BEGIN
    evaluate_methods(14);
    demand_warning;
END;
/

-- FOR THE DEMO (step 11)
SELECT method, test_days, mae_trips FROM prediction_eval ORDER BY mae_trips;

SELECT forecast_date, method, predicted_trips, predicted_revenue
FROM demand_forecast
ORDER BY forecast_date, method;
