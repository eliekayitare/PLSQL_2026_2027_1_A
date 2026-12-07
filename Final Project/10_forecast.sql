-- ===========================================================
-- 10_forecast.sql   
-- PREDICTION: next month's basket cost per market, with two methods
--   MOVING_AVG_3M      average of the last 3 observed months
--   LINEAR_REGRESSION  straight line fitted on all observed months of that market
-- Both are tested the same way: for each market, each of its last 6 months is predicted
-- using only EARLIER months, and the average absolute error (MAE, in RWF) is compared.
-- The method with the smaller MAE is marked is_selected = 'Y'.
-- USED IN THE SYSTEM: trigger T6 creates a FORECAST_RISK alert when the selected
-- forecast is more than ALERT_JUMP_PCT above the last observed cost.
-- ===========================================================

CREATE TABLE forecast_eval (
  eval_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_forecast_eval PRIMARY KEY,
  basket_id     NUMBER NOT NULL,
  method_name   VARCHAR2(30) NOT NULL,
  test_points   NUMBER NOT NULL,
  mae           NUMBER(14,2) NOT NULL,
  is_selected   CHAR(1) NOT NULL,
  evaluated_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT fk_fe_basket FOREIGN KEY (basket_id) REFERENCES basket(basket_id),
  CONSTRAINT ck_fe_sel CHECK (is_selected IN ('Y','N'))
);

CREATE OR REPLACE PACKAGE pkg_forecast AS
  PROCEDURE run_forecast (p_actor IN VARCHAR2,
                          p_test_points IN PLS_INTEGER DEFAULT 6,
                          p_min_history IN PLS_INTEGER DEFAULT 10);
END pkg_forecast;
/

CREATE OR REPLACE PACKAGE BODY pkg_forecast AS

  PROCEDURE run_forecast (p_actor IN VARCHAR2,
                          p_test_points IN PLS_INTEGER DEFAULT 6,
                          p_min_history IN PLS_INTEGER DEFAULT 10) IS
    l_user      app_user%ROWTYPE;
    l_basket_id NUMBER;
    l_last      DATE;
    l_target    DATE;
    l_tn        NUMBER;

    TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    tt t_num;                       -- month index of each observation
    yy t_num;                       -- basket cost of each observation
    n  PLS_INTEGER;

    TYPE t_row IS RECORD (market_id NUMBER, method_name VARCHAR2(30), predicted NUMBER);
    TYPE t_rows IS TABLE OF t_row INDEX BY PLS_INTEGER;
    l_rows t_rows;
    l_nr   PLS_INTEGER := 0;

    l_err_ma NUMBER := 0;
    l_err_lr NUMBER := 0;
    l_pts    NUMBER := 0;
    l_mae_ma NUMBER;
    l_mae_lr NUMBER;
    l_best   VARCHAR2(30);
    l_markets NUMBER := 0;

    FUNCTION ma3 (p_end IN PLS_INTEGER) RETURN NUMBER IS
    BEGIN
      RETURN (yy(p_end) + yy(p_end - 1) + yy(p_end - 2)) / 3;
    END ma3;

    -- straight line through points 1..p_end, evaluated at month index p_t
    FUNCTION lin (p_end IN PLS_INTEGER, p_t IN NUMBER) RETURN NUMBER IS
      sx NUMBER := 0; sy NUMBER := 0; sxy NUMBER := 0; sxx NUMBER := 0;
      den NUMBER; slope NUMBER; icpt NUMBER;
    BEGIN
      FOR i IN 1 .. p_end LOOP
        sx  := sx  + tt(i);
        sy  := sy  + yy(i);
        sxy := sxy + tt(i) * yy(i);
        sxx := sxx + tt(i) * tt(i);
      END LOOP;
      den := p_end * sxx - sx * sx;
      IF den = 0 THEN RETURN sy / p_end; END IF;
      slope := (p_end * sxy - sx * sy) / den;
      icpt  := (sy - slope * sx) / p_end;
      RETURN GREATEST(icpt + slope * p_t, 0);
    END lin;

  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ANALYST,ADMIN', 'run forecasts');

    BEGIN
      SELECT basket_id INTO l_basket_id FROM (
        SELECT basket_id FROM basket WHERE is_active = 'Y' ORDER BY basket_id DESC)
      WHERE ROWNUM = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'There is no active basket.');
    END;

    SELECT MAX(month_start) INTO l_last FROM basket_cost_monthly WHERE basket_id = l_basket_id;
    IF l_last IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state,
        'No basket costs yet. Run pkg_basket.calc_costs first.');
    END IF;
    l_target := ADD_MONTHS(l_last, 1);
    l_tn     := MONTHS_BETWEEN(l_target, DATE '2024-01-01');

    FOR m IN (SELECT DISTINCT market_id FROM basket_cost_monthly WHERE basket_id = l_basket_id) LOOP
      tt.DELETE; yy.DELETE; n := 0;
      FOR r IN (SELECT MONTHS_BETWEEN(month_start, DATE '2024-01-01') AS t, basket_cost
                FROM   basket_cost_monthly
                WHERE  basket_id = l_basket_id AND market_id = m.market_id
                ORDER  BY month_start) LOOP
        n := n + 1; tt(n) := r.t; yy(n) := r.basket_cost;
      END LOOP;

      -- need enough history and a recent observation (one of the last 3 months)
      IF n >= p_min_history AND tt(n) >= l_tn - 3 THEN
        l_markets := l_markets + 1;
        -- test: predict each of the last p_test_points months from earlier months only
        FOR k IN (n - p_test_points + 1) .. n LOOP
          IF k > 4 THEN
            l_err_ma := l_err_ma + ABS(yy(k) - ma3(k - 1));
            l_err_lr := l_err_lr + ABS(yy(k) - lin(k - 1, tt(k)));
            l_pts    := l_pts + 1;
          END IF;
        END LOOP;
        -- forecast for next month with all history
        l_nr := l_nr + 1; l_rows(l_nr).market_id := m.market_id;
        l_rows(l_nr).method_name := 'MOVING_AVG_3M';     l_rows(l_nr).predicted := ROUND(ma3(n), 2);
        l_nr := l_nr + 1; l_rows(l_nr).market_id := m.market_id;
        l_rows(l_nr).method_name := 'LINEAR_REGRESSION'; l_rows(l_nr).predicted := ROUND(lin(n, l_tn), 2);
      END IF;
    END LOOP;

    IF l_pts = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state,
        'Not enough history to test the methods (need ' || p_min_history || '+ months in at least one market).');
    END IF;

    l_mae_ma := ROUND(l_err_ma / l_pts, 2);
    l_mae_lr := ROUND(l_err_lr / l_pts, 2);
    l_best   := CASE WHEN l_mae_lr <= l_mae_ma THEN 'LINEAR_REGRESSION' ELSE 'MOVING_AVG_3M' END;

    DELETE FROM forecast      WHERE basket_id = l_basket_id AND target_month = l_target;
    DELETE FROM forecast_eval WHERE basket_id = l_basket_id;

    INSERT INTO forecast_eval (basket_id, method_name, test_points, mae, is_selected)
    VALUES (l_basket_id, 'MOVING_AVG_3M', l_pts, l_mae_ma, CASE WHEN l_best = 'MOVING_AVG_3M' THEN 'Y' ELSE 'N' END);
    INSERT INTO forecast_eval (basket_id, method_name, test_points, mae, is_selected)
    VALUES (l_basket_id, 'LINEAR_REGRESSION', l_pts, l_mae_lr, CASE WHEN l_best = 'LINEAR_REGRESSION' THEN 'Y' ELSE 'N' END);

    FORALL i IN 1 .. l_nr
      INSERT INTO forecast (market_id, basket_id, target_month, method_name, predicted_cost, test_error_mae, is_selected)
      VALUES (l_rows(i).market_id, l_basket_id, l_target, l_rows(i).method_name, l_rows(i).predicted,
              CASE WHEN l_rows(i).method_name = 'MOVING_AVG_3M' THEN l_mae_ma ELSE l_mae_lr END,
              CASE WHEN l_rows(i).method_name = l_best THEN 'Y' ELSE 'N' END);

    pkg_security.log_action('FORECAST', TO_CHAR(l_target, 'YYYY-MM'), 'DECISION', NULL,
      'best=' || l_best || '; MAE moving avg=' || l_mae_ma || ', regression=' || l_mae_lr ||
      '; markets=' || l_markets);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Forecast for ' || TO_CHAR(l_target, 'YYYY-MM') || ' made for ' || l_markets || ' markets.');
    DBMS_OUTPUT.PUT_LINE('Test points: ' || l_pts || ' | MAE moving average = ' || l_mae_ma ||
                         ' RWF | MAE regression = ' || l_mae_lr || ' RWF');
    DBMS_OUTPUT.PUT_LINE('Selected method: ' || l_best);
  END run_forecast;
END pkg_forecast;
/

-- T6: the selected forecast is USED: a predicted jump creates an alert
CREATE OR REPLACE TRIGGER trg_forecast_risk
AFTER INSERT ON forecast
FOR EACH ROW
WHEN (NEW.is_selected = 'Y')
DECLARE
  l_last  NUMBER;
  l_limit NUMBER;
  l_chg   NUMBER;
  l_n     NUMBER;
BEGIN
  BEGIN
    SELECT basket_cost INTO l_last FROM (
      SELECT basket_cost FROM basket_cost_monthly
      WHERE  market_id = :NEW.market_id AND basket_id = :NEW.basket_id
      ORDER  BY month_start DESC)
    WHERE ROWNUM = 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN l_last := NULL;
  END;

  IF l_last IS NOT NULL AND l_last > 0 THEN
    SELECT setting_value INTO l_limit FROM system_setting WHERE setting_key = 'ALERT_JUMP_PCT';
    l_chg := ROUND((:NEW.predicted_cost - l_last) / l_last * 100, 1);
    IF l_chg > l_limit THEN
      SELECT COUNT(*) INTO l_n FROM app_alert
      WHERE  market_id = :NEW.market_id AND month_start = :NEW.target_month AND alert_type = 'FORECAST_RISK';
      IF l_n = 0 THEN
        INSERT INTO app_alert (market_id, month_start, alert_type, message)
        VALUES (:NEW.market_id, :NEW.target_month, 'FORECAST_RISK',
                'Forecast basket cost ' || :NEW.predicted_cost || ' RWF is ' || l_chg ||
                '% above the last observed ' || l_last || ' RWF (' || :NEW.method_name || ').');
      END IF;
    END IF;
  END IF;
END trg_forecast_risk;
/

-- ---------- Views for the website and for the AI (the AI may read ONLY v_ai_*) ----------
CREATE OR REPLACE VIEW v_ai_prices AS
SELECT TRUNC(p.price_date, 'MM') AS month_start, r.region_name, d.district_name, m.market_name,
       c.commodity_name, u.unit_code, ROUND(AVG(p.price_rwf), 2) AS avg_price_rwf, COUNT(*) AS n_prices
FROM   price_record p
JOIN   market m ON m.market_id = p.market_id
JOIN   district d ON d.district_id = m.district_id
JOIN   region r ON r.region_id = d.region_id
JOIN   commodity c ON c.commodity_id = p.commodity_id
JOIN   unit_of_measure u ON u.unit_id = p.unit_id
WHERE  p.review_status = 'VALID' AND p.price_type = 'Retail'
GROUP  BY TRUNC(p.price_date, 'MM'), r.region_name, d.district_name, m.market_name, c.commodity_name, u.unit_code;

CREATE OR REPLACE VIEW v_ai_affordability AS
SELECT month_start, region_name, district_name, market_name, basket_cost,
       items_priced, change_pct, afford_pct, level_code
FROM   v_affordability;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT a.created_at, a.month_start, m.market_name, a.alert_type, a.status, a.message
FROM   app_alert a JOIN market m ON m.market_id = a.market_id;

CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT f.target_month, r.region_name, m.market_name, f.method_name, f.predicted_cost,
       f.test_error_mae, f.is_selected
FROM   forecast f
JOIN   market m ON m.market_id = f.market_id
JOIN   district d ON d.district_id = m.district_id
JOIN   region r ON r.region_id = d.region_id;

CREATE OR REPLACE VIEW v_ai_forecast_eval AS
SELECT method_name, test_points, mae AS mae_rwf, is_selected FROM forecast_eval;

CREATE OR REPLACE VIEW v_ai_basket AS
SELECT b.basket_name, c.commodity_name, bi.qty_per_month   -- kg per month, or litres for Oil
FROM   basket b
JOIN   basket_item bi ON bi.basket_id = b.basket_id
JOIN   commodity c ON c.commodity_id = bi.commodity_id;

-- The AI user may read ONLY these views, nothing else.
GRANT SELECT ON v_ai_prices         TO ai_reader;
GRANT SELECT ON v_ai_affordability  TO ai_reader;
GRANT SELECT ON v_ai_alerts         TO ai_reader;
GRANT SELECT ON v_ai_forecast       TO ai_reader;
GRANT SELECT ON v_ai_forecast_eval  TO ai_reader;
GRANT SELECT ON v_ai_basket         TO ai_reader;

SHOW ERRORS

-- ===========================================================
 SET SERVEROUTPUT ON
 BEGIN pkg_forecast.run_forecast('analyst1'); 
 END;
 /
SELECT method_name, test_points, mae_rwf, is_selected FROM v_ai_forecast_eval;
SELECT market_name, method_name, predicted_cost, is_selected FROM v_ai_forecast
 WHERE is_selected = 'Y' ORDER BY market_name;
SELECT alert_type, COUNT(*) FROM app_alert GROUP BY alert_type;
-- ===========================================================


SET SERVEROUTPUT ON
BEGIN pkg_admin.set_setting('admin', 'ALERT_JUMP_PCT', 1); END;
/
BEGIN pkg_forecast.run_forecast('analyst1'); END;
/
SELECT alert_type, COUNT(*) FROM app_alert GROUP BY alert_type;
BEGIN pkg_admin.set_setting('admin', 'ALERT_JUMP_PCT', 15); END;
/