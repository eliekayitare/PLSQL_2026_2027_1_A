-- Creates pkg_forecasts, which the forecast notebook calls to save each model's test error and the next-year predictions.

CREATE OR REPLACE PACKAGE pkg_forecasts IS

  PROCEDURE save_eval (p_user_id    IN NUMBER,
                       p_item_id    IN NUMBER,
                       p_measure    IN VARCHAR2,
                       p_method     IN VARCHAR2,
                       p_test_start IN NUMBER,
                       p_test_end   IN NUMBER,
                       p_mae        IN NUMBER,
                       p_is_chosen  IN VARCHAR2);

  PROCEDURE save_forecast (p_user_id IN NUMBER,
                           p_item_id IN NUMBER,
                           p_year    IN NUMBER,
                           p_measure IN VARCHAR2,
                           p_value   IN NUMBER,
                           p_model   IN VARCHAR2);

END pkg_forecasts;
/

CREATE OR REPLACE PACKAGE BODY pkg_forecasts IS

  PROCEDURE check_method (p_method IN VARCHAR2) IS
  BEGIN
    IF p_method NOT IN ('LINEAR_REGRESSION', 'RANDOM_FOREST') THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input,
        'Method must be LINEAR_REGRESSION or RANDOM_FOREST, not ' || p_method);
    END IF;
  END check_method;

  PROCEDURE save_eval (p_user_id    IN NUMBER,
                       p_item_id    IN NUMBER,
                       p_measure    IN VARCHAR2,
                       p_method     IN VARCHAR2,
                       p_test_start IN NUMBER,
                       p_test_end   IN NUMBER,
                       p_mae        IN NUMBER,
                       p_is_chosen  IN VARCHAR2) IS
  BEGIN
    pkg_rules.check_access(p_user_id, 'SAVE_FORECAST');
    check_method(p_method);

    IF p_mae IS NULL OR p_mae < 0 THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'The test error (MAE) cannot be empty or negative');
    END IF;

    MERGE INTO prediction_eval e
    USING (SELECT p_item_id AS item_id, p_measure AS measure, p_method AS method FROM dual) s
    ON (e.item_id = s.item_id AND e.measure = s.measure AND e.method = s.method)
    WHEN MATCHED THEN UPDATE SET
      e.test_start_year = p_test_start,
      e.test_end_year   = p_test_end,
      e.mae             = p_mae,
      e.is_chosen       = p_is_chosen,
      e.created_at      = SYSTIMESTAMP
    WHEN NOT MATCHED THEN INSERT
      (item_id, measure, method, test_start_year, test_end_year, mae, is_chosen)
    VALUES
      (p_item_id, p_measure, p_method, p_test_start, p_test_end, p_mae, p_is_chosen);
  END save_eval;

  PROCEDURE save_forecast (p_user_id IN NUMBER,
                           p_item_id IN NUMBER,
                           p_year    IN NUMBER,
                           p_measure IN VARCHAR2,
                           p_value   IN NUMBER,
                           p_model   IN VARCHAR2) IS
  BEGIN
    pkg_rules.check_access(p_user_id, 'SAVE_FORECAST');
    check_method(p_model);

    IF p_value IS NULL OR p_value < 0 THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule1, 'Rule 1: a forecast cannot be empty or negative');
    END IF;

    MERGE INTO forecasts f
    USING (SELECT p_item_id AS item_id, p_year AS forecast_year, p_measure AS measure FROM dual) s
    ON (f.item_id = s.item_id AND f.forecast_year = s.forecast_year AND f.measure = s.measure)
    WHEN MATCHED THEN UPDATE SET
      f.predicted_value = p_value,
      f.model_name      = p_model,
      f.created_by      = p_user_id,
      f.created_at      = SYSTIMESTAMP
    WHEN NOT MATCHED THEN INSERT
      (item_id, forecast_year, measure, predicted_value, model_name, created_by)
    VALUES
      (p_item_id, p_year, p_measure, p_value, p_model, p_user_id);
  END save_forecast;

END pkg_forecasts;
/

SHOW ERRORS
