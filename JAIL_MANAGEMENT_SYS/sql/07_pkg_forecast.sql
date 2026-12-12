
-- =====================================================================
-- JailWatch | 07_pkg_forecast.sql (Run as JAILWATCH)
--
-- This package predicts the population of each jail for the next
-- 30 days using two different forecasting methods.
--
-- 1. MOVING_AVG:
--    Uses the average population recorded over the last 28 days.
--
-- 2. LINEAR_TREND:
--    Uses population records from the last 90 days to calculate
--    the expected population trend.
--
-- BACK-TESTING:
-- The package tests both methods using the most recent 30 days
-- of available records. It compares their MAE and MAPE results
-- and selects the method with the lower MAE.
--
-- Records marked as OUTLIER_MODERATE are excluded from calculations.
--
-- The selected forecast is also used by the system. If it predicts
-- that a jail will exceed its capacity, the forecast trigger creates
-- a FORECAST_OVER alert.
-- =====================================================================

SET DEFINE OFF


CREATE OR REPLACE PACKAGE forecast_pkg AS

  -- Set the number of days used by each forecasting method.
  c_ma_window  CONSTANT PLS_INTEGER := 28;
  c_lr_window  CONSTANT PLS_INTEGER := 90;
  c_test_days  CONSTANT PLS_INTEGER := 30;
  c_min_points CONSTANT PLS_INTEGER := 60;   -- Minimum records required in the last 120 days.

  -- Generate a forecast for one facility.
  FUNCTION run_forecast (p_facility_id IN NUMBER, p_horizon IN PLS_INTEGER DEFAULT 30) RETURN NUMBER;

  -- Generate forecasts for all active local jails, or for one selected state.
  PROCEDURE run_all (p_state_code IN VARCHAR2 DEFAULT NULL,
                     p_runs OUT PLS_INTEGER, p_skipped OUT PLS_INTEGER);

END forecast_pkg;
/


CREATE OR REPLACE PACKAGE BODY forecast_pkg AS


  -- Calculate the values needed for both forecasting methods
  -- using records available up to the selected training date.
  PROCEDURE fit (p_facility_id IN NUMBER, p_train_end IN DATE,
                 p_ma OUT NUMBER, p_a OUT NUMBER, p_b OUT NUMBER) IS

  BEGIN

    -- Calculate the average population over the last 28 days.
    SELECT AVG(population) INTO p_ma
      FROM daily_counts dc
     WHERE dc.facility_id = p_facility_id
       AND dc.count_date >  p_train_end - c_ma_window
       AND dc.count_date <= p_train_end
       AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                        WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE');


    -- Calculate the intercept and slope for the linear trend method.
    SELECT REGR_INTERCEPT(population, count_date - p_train_end),
           REGR_SLOPE    (population, count_date - p_train_end)
      INTO p_a, p_b
      FROM daily_counts dc
     WHERE dc.facility_id = p_facility_id
       AND dc.count_date >  p_train_end - c_lr_window
       AND dc.count_date <= p_train_end
       AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                        WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE');


    -- If there are not enough records to calculate a trend,
    -- use a flat line based on the moving average.
    IF p_b IS NULL THEN
      p_b := 0;
      p_a := p_ma;
    END IF;

  END fit;



  -- Generate and save a population forecast for one facility.
  FUNCTION run_forecast (p_facility_id IN NUMBER, p_horizon IN PLS_INTEGER DEFAULT 30) RETURN NUMBER IS

    l_f          facilities%ROWTYPE;
    l_last       DATE;
    l_points     PLS_INTEGER;
    l_train_end  DATE;
    l_ma NUMBER; l_a NUMBER; l_b NUMBER;
    l_ma_mae NUMBER; l_lr_mae NUMBER; l_ma_mape NUMBER; l_lr_mape NUMBER; l_ntest PLS_INTEGER;
    l_best       VARCHAR2(15);
    l_run_id     NUMBER;

    TYPE t_date IS TABLE OF DATE         INDEX BY PLS_INTEGER;
    TYPE t_num  IS TABLE OF NUMBER       INDEX BY PLS_INTEGER;
    TYPE t_v15  IS TABLE OF VARCHAR2(15) INDEX BY PLS_INTEGER;
    TYPE t_c1   IS TABLE OF CHAR(1)      INDEX BY PLS_INTEGER;

    f_date t_date;
    f_pred t_num;
    f_meth t_v15;
    f_best t_c1;

    i PLS_INTEGER := 0;

  BEGIN

    -- Check whether the current user has permission to run forecasts.
    sec_pkg.require('RUN_FORECAST', p_facility_id);


    -- Make sure the requested forecast period is between 1 and 90 days.
    IF p_horizon NOT BETWEEN 1 AND 90 THEN
      err_pkg.raise_error(-20050, 'Horizon must be between 1 and 90 days.');
    END IF;


    -- Get the facility details. Return an error if it does not exist.
    BEGIN
      SELECT * INTO l_f FROM facilities WHERE facility_id = p_facility_id;

    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20010, 'Facility #' || p_facility_id || ' does not exist.');
    END;


    -- Forecasts are only available for active local jails.
    IF l_f.facility_type <> 'LOCAL' OR l_f.status <> 'ACTIVE' THEN
      err_pkg.raise_error(-20050, l_f.roster_id || ' is ' || l_f.status || '/' || l_f.facility_type ||
                                  '; forecasts are only made for ACTIVE local jails.');
    END IF;


    -- Find the latest available population date, excluding moderate outliers.
    SELECT MAX(count_date) INTO l_last
      FROM daily_counts dc
     WHERE dc.facility_id = p_facility_id
       AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                        WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE');


    -- Count the valid records available in the last 120 days.
    SELECT COUNT(*) INTO l_points
      FROM daily_counts dc
     WHERE dc.facility_id = p_facility_id AND dc.count_date > l_last - 120
       AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                        WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE');


    -- Stop if there is not enough historical data to make a reliable forecast.
    IF l_last IS NULL OR l_points < c_min_points THEN
      err_pkg.raise_error(-20050, l_f.roster_id || ' has only ' || NVL(l_points, 0) ||
                          ' days in the last 120; at least ' || c_min_points || ' are needed.');
    END IF;


    -- STEP 1: Test both forecasting methods using the last 30 days.
    -- The models are trained using older records and tested on recent records.
    l_train_end := l_last - c_test_days;

    fit(p_facility_id, l_train_end, l_ma, l_a, l_b);


    -- Compare the predictions with actual population records.
    -- MAE measures the average prediction error in people.
    -- MAPE measures the average prediction error as a percentage.
    SELECT AVG(ABS(population - l_ma)),
           AVG(ABS(population - GREATEST(l_a + l_b * (count_date - l_train_end), 0))),
           100 * AVG(ABS(population - l_ma) / GREATEST(population, 1)),
           100 * AVG(ABS(population - GREATEST(l_a + l_b * (count_date - l_train_end), 0)) / GREATEST(population, 1)),
           COUNT(*)
      INTO l_ma_mae, l_lr_mae, l_ma_mape, l_lr_mape, l_ntest
      FROM daily_counts dc
     WHERE dc.facility_id = p_facility_id
       AND dc.count_date > l_train_end
       AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                        WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE');


    -- Make sure there are enough records to compare the two methods.
    IF l_ntest < 10 OR l_ma IS NULL THEN
      err_pkg.raise_error(-20050, l_f.roster_id || ' has too few recent days to test the forecast.');
    END IF;


    -- Select the method with the lower average prediction error.
    l_best := CASE WHEN l_lr_mae < l_ma_mae THEN 'LINEAR_TREND' ELSE 'MOVING_AVG' END;


    -- STEP 2: Train both methods again using all available valid records.
    fit(p_facility_id, l_last, l_ma, l_a, l_b);


    -- Save the forecasting run and its accuracy results.
    INSERT INTO forecast_runs (facility_id, run_by, last_data_date, horizon_days, test_days,
                               ma_mae, lr_mae, ma_mape, lr_mape, best_method)
    VALUES (p_facility_id, sec_pkg.current_user_id, l_last, p_horizon, c_test_days,
            ROUND(l_ma_mae, 2), ROUND(l_lr_mae, 2), ROUND(l_ma_mape, 2), ROUND(l_lr_mape, 2), l_best)
    RETURNING run_id INTO l_run_id;


    -- Generate future population predictions using both methods.
    FOR h IN 1 .. p_horizon LOOP

      -- Save the moving average prediction for the current day.
      i := i + 1;
      f_date(i) := l_last + h;
      f_meth(i) := 'MOVING_AVG';
      f_pred(i) := ROUND(l_ma, 1);
      f_best(i) := CASE WHEN l_best = 'MOVING_AVG' THEN 'Y' ELSE 'N' END;


      -- Save the linear trend prediction for the same day.
      i := i + 1;
      f_date(i) := l_last + h;
      f_meth(i) := 'LINEAR_TREND';
      f_pred(i) := ROUND(GREATEST(l_a + l_b * h, 0), 1);
      f_best(i) := CASE WHEN l_best = 'LINEAR_TREND' THEN 'Y' ELSE 'N' END;

    END LOOP;


    -- Insert all generated predictions into the FORECASTS table.
    FORALL k IN 1 .. f_date.COUNT
      INSERT INTO forecasts (run_id, facility_id, method, target_date, predicted_population, is_best)
      VALUES (l_run_id, p_facility_id, f_meth(k), f_date(k), f_pred(k), f_best(k));


    -- Record the selected forecasting method and its accuracy in the audit log.
    sec_pkg.log_audit('FORECAST_RUNS', TO_CHAR(l_run_id), 'DECISION', 'BEST_METHOD', NULL, l_best,
      l_f.roster_id || ': MA MAE ' || ROUND(l_ma_mae, 1) || ' vs LR MAE ' || ROUND(l_lr_mae, 1));


    -- Return the ID of the completed forecasting run.
    RETURN l_run_id;

  END run_forecast;



  -- Generate forecasts for all active local jails, optionally filtered by state.
  PROCEDURE run_all (p_state_code IN VARCHAR2 DEFAULT NULL,
                     p_runs OUT PLS_INTEGER, p_skipped OUT PLS_INTEGER) IS

    TYPE t_ids IS TABLE OF facilities.facility_id%TYPE;

    l_ids t_ids;
    l_run NUMBER;

  BEGIN

    -- Check that the current user is allowed to run forecasts for the selected area.
    sec_pkg.require('RUN_FORECAST', NULL, NVL(p_state_code, 'ALL'));

    p_runs := 0;
    p_skipped := 0;


    -- Collect the IDs of all active local jails in the selected state.
    SELECT facility_id BULK COLLECT INTO l_ids
      FROM facilities
     WHERE status = 'ACTIVE' AND facility_type = 'LOCAL'
       AND (p_state_code IS NULL OR state_code = p_state_code)
     ORDER BY facility_id;


    -- Generate a forecast for each facility.
    FOR i IN 1 .. l_ids.COUNT LOOP

      BEGIN
        l_run  := run_forecast(l_ids(i));
        p_runs := p_runs + 1;

      -- Skip facilities that do not have enough historical records.
      EXCEPTION
        WHEN err_pkg.e_not_enough_history THEN
          p_skipped := p_skipped + 1;
      END;


      -- Save progress after every 100 facilities.
      IF MOD(i, 100) = 0 THEN COMMIT; END IF;

    END LOOP;


    -- Save all remaining changes after processing the facilities.
    COMMIT;

  END run_all;

END forecast_pkg;
/
