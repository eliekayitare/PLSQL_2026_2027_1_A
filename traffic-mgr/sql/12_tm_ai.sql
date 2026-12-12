-- =============================================================================
-- 12_tm_ai.sql  --  Connect as TM to TM_PRIMARY
-- TM_AI package: OML model training, evaluation, forecasting, scaling decisions
-- =============================================================================

CREATE OR REPLACE PACKAGE tm_ai IS
  PROCEDURE train_model(p_algo IN VARCHAR2 DEFAULT 'ALGO_GENERALIZED_LINEAR_MODEL');
  PROCEDURE evaluate;
  FUNCTION  predict_rpm(p_at IN TIMESTAMP) RETURN NUMBER;
  FUNCTION  desired_replicas(p_rpm IN NUMBER) RETURN NUMBER;
  PROCEDURE decide(p_run_id IN NUMBER);
END tm_ai;
/

CREATE OR REPLACE PACKAGE BODY tm_ai IS

  c_model_name CONSTANT VARCHAR2(30) := 'TM_LOAD_MODEL';

  -- Train/validate/test date splits (NASA logs: Jul-Aug 1995)
  c_train_from CONSTANT DATE := DATE '1995-07-01';
  c_train_to   CONSTANT DATE := DATE '1995-07-25';
  c_val_from   CONSTANT DATE := DATE '1995-07-25';
  c_val_to     CONSTANT DATE := DATE '1995-08-01';
  c_test_from  CONSTANT DATE := DATE '1995-08-04';
  c_test_to    CONSTANT DATE := DATE '1995-09-01';

  -- -------------------------------------------------------------------------
  -- train_model: build (or rebuild) the OML regression model
  -- -------------------------------------------------------------------------
  PROCEDURE train_model(p_algo IN VARCHAR2 DEFAULT 'ALGO_GENERALIZED_LINEAR_MODEL') IS
    v_settings DBMS_DATA_MINING.SETTING_LIST;
    v_query    VARCHAR2(1000);
  BEGIN
    check_access('ADMIN');

    -- Drop existing model if present
    BEGIN
      DBMS_DATA_MINING.DROP_MODEL(c_model_name);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    v_settings('ALGO_NAME')           := p_algo;
    v_settings('PREP_AUTO')           := 'ON';
    v_settings('ODMS_MISSING_VALUE_TREATMENT') := 'ODMS_MISSING_VALUE_MEAN_MODE';

    v_query :=
      'SELECT bucket_ts, hour_of_day, day_of_week, is_weekend, '
      || 'lag_1, lag_2, lag_3, avg_last_hour, same_time_yesterday, target_rpm '
      || 'FROM v_load_features '
      || 'WHERE is_gap = 0 '
      || 'AND CAST(bucket_ts AS DATE) >= DATE ''1995-07-01'' '
      || 'AND CAST(bucket_ts AS DATE) <  DATE ''1995-07-25'' '
      || 'AND target_rpm IS NOT NULL';

    DBMS_DATA_MINING.CREATE_MODEL2(
      model_name         => c_model_name,
      mining_function    => DBMS_DATA_MINING.REGRESSION,
      data_query         => v_query,
      set_list           => v_settings,
      target_column_name => 'TARGET_RPM',
      case_id_column_name=> 'BUCKET_TS'
    );

    tm_log('TM_AI','Model '||c_model_name||' trained with '||p_algo,'INFO');
  END train_model;

  -- -------------------------------------------------------------------------
  -- evaluate: score GLM, naive, and seasonal-naive against validation split
  -- -------------------------------------------------------------------------
  PROCEDURE evaluate IS
    v_mae_glm   NUMBER; v_rmse_glm   NUMBER;
    v_mae_naive NUMBER; v_rmse_naive NUMBER;
    v_mae_seas  NUMBER; v_rmse_seas  NUMBER;

    -- Scoring query over validation window
    CURSOR c_val IS
      SELECT target_rpm AS actual,
             lag_1 / 5.0 AS naive_pred,
             same_time_yesterday / 5.0 AS seas_pred
      FROM   v_load_features
      WHERE  is_gap = 0
        AND  CAST(bucket_ts AS DATE) >= c_val_from
        AND  CAST(bucket_ts AS DATE) <  c_val_to
        AND  target_rpm IS NOT NULL;
  BEGIN
    check_access('ADMIN');

    -- Evaluate model predictions (dynamic SQL avoids compile-time model check)
    EXECUTE IMMEDIATE
      'SELECT AVG(ABS(PREDICTION(TM_LOAD_MODEL USING *) - target_rpm)), '
      || 'SQRT(AVG(POWER(PREDICTION(TM_LOAD_MODEL USING *) - target_rpm, 2))) '
      || 'FROM v_load_features '
      || 'WHERE is_gap = 0 '
      || 'AND CAST(bucket_ts AS DATE) >= :1 '
      || 'AND CAST(bucket_ts AS DATE) < :2 '
      || 'AND target_rpm IS NOT NULL'
    INTO v_mae_glm, v_rmse_glm USING c_val_from, c_val_to;

    -- Evaluate naive baselines
    FOR r IN c_val LOOP
      v_mae_naive  := NVL(v_mae_naive,0)  + ABS(r.naive_pred - r.actual);
      v_rmse_naive := NVL(v_rmse_naive,0) + POWER(r.naive_pred - r.actual, 2);
      v_mae_seas   := NVL(v_mae_seas,0)   + ABS(r.seas_pred   - r.actual);
      v_rmse_seas  := NVL(v_rmse_seas,0)  + POWER(r.seas_pred - r.actual, 2);
    END LOOP;

    INSERT INTO model_eval(algorithm, mae, rmse, train_from, train_to, test_from, test_to)
    VALUES ('GLM',            v_mae_glm,   v_rmse_glm,
            c_train_from, c_train_to, c_val_from, c_val_to);
    INSERT INTO model_eval(algorithm, mae, rmse, train_from, train_to, test_from, test_to)
    VALUES ('NAIVE_LAG1',     v_mae_naive, SQRT(v_rmse_naive),
            c_train_from, c_train_to, c_val_from, c_val_to);
    INSERT INTO model_eval(algorithm, mae, rmse, train_from, train_to, test_from, test_to)
    VALUES ('NAIVE_SEASONAL', v_mae_seas,  SQRT(v_rmse_seas),
            c_train_from, c_train_to, c_val_from, c_val_to);
    COMMIT;

    tm_log('TM_AI',
      'Eval done. GLM MAE='||ROUND(v_mae_glm,3)
      ||' Naive MAE='||ROUND(v_mae_naive,3),'INFO');
  END evaluate;

  -- -------------------------------------------------------------------------
  -- predict_rpm: forecast req/min 15 minutes from p_at using the OML model
  -- -------------------------------------------------------------------------
  FUNCTION predict_rpm(p_at IN TIMESTAMP) RETURN NUMBER IS
    v_rpm NUMBER;
  BEGIN
    EXECUTE IMMEDIATE
      'SELECT PREDICTION(TM_LOAD_MODEL USING '
      || 'hour_of_day, day_of_week, is_weekend, '
      || 'lag_1, lag_2, lag_3, avg_last_hour, same_time_yesterday) '
      || 'FROM v_load_features '
      || 'WHERE bucket_ts = (SELECT MAX(bucket_ts) FROM traffic_5min '
      || 'WHERE bucket_ts <= :1 AND is_gap = 0)'
    INTO v_rpm USING p_at;
    RETURN GREATEST(0, v_rpm);
  EXCEPTION
    WHEN OTHERS THEN
      -- Fallback to observed rate if model unavailable
      SELECT NVL(req_count,0) / 5.0 INTO v_rpm
      FROM   traffic_5min
      WHERE  bucket_ts = (SELECT MAX(bucket_ts) FROM traffic_5min WHERE bucket_ts <= p_at);
      RETURN GREATEST(0, v_rpm);
  END predict_rpm;

  -- -------------------------------------------------------------------------
  -- desired_replicas: apply sizing formula with safety clamps
  -- -------------------------------------------------------------------------
  FUNCTION desired_replicas(p_rpm IN NUMBER) RETURN NUMBER IS
    v_cap     NUMBER := tm_param('CAPACITY_RPM');
    v_head    NUMBER := tm_param('HEADROOM');
    v_min     NUMBER := tm_param('MIN_REPLICAS');
    v_max     NUMBER := tm_param('MAX_REPLICAS');
  BEGIN
    RETURN LEAST(v_max, GREATEST(v_min,
             CEIL(p_rpm * (1 + v_head) / v_cap)));
  END desired_replicas;

  -- -------------------------------------------------------------------------
  -- decide: write one SCALING_DECISION row for the current moment
  -- -------------------------------------------------------------------------
  PROCEDURE decide(p_run_id IN NUMBER) IS
    v_run      run%ROWTYPE;
    v_obs_rpm  NUMBER;
    v_pred_rpm NUMBER;
    v_cur_rep  NUMBER;
    v_des_rep  NUMBER;
    v_reason   VARCHAR2(500);
  BEGIN
    SELECT * INTO v_run FROM run WHERE run_id = p_run_id;

    -- Observed rpm: requests in the last 5-minute bucket
    SELECT NVL(req_count,0) / 5.0 INTO v_obs_rpm
    FROM   traffic_5min
    WHERE  bucket_ts = (SELECT MAX(bucket_ts) FROM traffic_5min
                        WHERE bucket_ts <= SYSTIMESTAMP);

    -- Current replica count
    SELECT COUNT(*) INTO v_cur_rep FROM replica WHERE status = 'ACTIVE';

    CASE v_run.scaling_mode
      WHEN 'STATIC' THEN
        v_pred_rpm := v_obs_rpm;
        v_des_rep  := tm_param('STATIC_REPLICAS');
        v_reason   := 'Static mode: fixed '||v_des_rep||' replicas';
      WHEN 'REACTIVE' THEN
        v_pred_rpm := v_obs_rpm;
        v_des_rep  := desired_replicas(v_obs_rpm);
        v_reason   := 'Reactive: observed '||ROUND(v_obs_rpm,1)||
                      ' rpm -> '||v_des_rep||' replicas';
      ELSE  -- AI
        v_pred_rpm := predict_rpm(SYSTIMESTAMP);
        v_des_rep  := desired_replicas(v_pred_rpm);
        v_reason   := 'AI: predicted '||ROUND(v_pred_rpm,1)||
                      ' rpm, capacity '||tm_param('CAPACITY_RPM')||
                      ' rpm/replica: '||v_cur_rep||' -> '||v_des_rep;
    END CASE;

    INSERT INTO scaling_decision(
      run_id, observed_rpm, predicted_rpm, current_replicas, desired_replicas,
      scaling_mode, reason)
    VALUES (p_run_id, v_obs_rpm, v_pred_rpm, v_cur_rep, v_des_rep,
            v_run.scaling_mode, v_reason);
    COMMIT;

    tm_log('TM_AI', v_reason, 'INFO');
  END decide;

END tm_ai;
/
