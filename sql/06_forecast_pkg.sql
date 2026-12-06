/* =====================================================================
   06_forecast_pkg.sql      RUN AS: remit_app
   PREDICTION (Question 4): average total cost of sending money on each
   corridor for the next two quarters.

   Two methods are compared on every corridor:
     LINEAR     - straight-line trend (least squares) over all quarters
     MOVING_AVG - average of the last 4 quarters

   Backtest: hide the last 4 known quarters, predict them with each
   method using only the earlier quarters, and measure the Mean Absolute
   Error (MAE, in percentage points). The method with the lower MAE is
   marked is_best = 'Y' for that corridor.

   The prediction is used by the system:
     - trigger trg_forecasts_warning warns users when the best forecast
       says the cost will rise
     - view v_q4_forecast_window tells users which quarter is cheaper
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

CREATE OR REPLACE PACKAGE forecast_pkg AS
  c_holdout CONSTANT PLS_INTEGER := 4;   -- quarters hidden for the backtest
  c_min_obs CONSTANT PLS_INTEGER := 8;   -- corridors need at least 8 quarters

  PROCEDURE run_all(p_user_id IN NUMBER);
  PROCEDURE summary(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  -- 8103 -> '2025_3Q'
  FUNCTION period_label(p_index IN NUMBER) RETURN VARCHAR2;
END forecast_pkg;
/

CREATE OR REPLACE PACKAGE BODY forecast_pkg AS

  TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  FUNCTION period_label(p_index IN NUMBER) RETURN VARCHAR2 IS
    v_year NUMBER := FLOOR((p_index - 1) / 4);
  BEGIN
    RETURN v_year || '_' || (p_index - v_year * 4) || 'Q';
  END period_label;

  -- least-squares line through points (x(from..to), y(from..to))
  PROCEDURE fit_line(x t_num, y t_num, p_from PLS_INTEGER, p_to PLS_INTEGER,
                     o_slope OUT NUMBER, o_icpt OUT NUMBER) IS
    n   NUMBER := p_to - p_from + 1;
    sx  NUMBER := 0; sy NUMBER := 0; sxy NUMBER := 0; sxx NUMBER := 0;
    den NUMBER;
  BEGIN
    FOR i IN p_from .. p_to LOOP
      sx  := sx  + x(i);
      sy  := sy  + y(i);
      sxy := sxy + x(i) * y(i);
      sxx := sxx + x(i) * x(i);
    END LOOP;
    den := n * sxx - sx * sx;
    IF den = 0 THEN
      o_slope := 0;
    ELSE
      o_slope := (n * sxy - sx * sy) / den;
    END IF;
    o_icpt := (sy - o_slope * sx) / n;
  END fit_line;

  FUNCTION avg_of(y t_num, p_from PLS_INTEGER, p_to PLS_INTEGER) RETURN NUMBER IS
    s NUMBER := 0;
  BEGIN
    FOR i IN p_from .. p_to LOOP s := s + y(i); END LOOP;
    RETURN s / (p_to - p_from + 1);
  END avg_of;

  PROCEDURE run_all(p_user_id IN NUMBER) IS
    x        t_num;       -- quarter index (centred on the first quarter)
    y        t_num;       -- average total cost % of that quarter
    v_x0     NUMBER;
    n        PLS_INTEGER;
    v_slope  NUMBER;
    v_icpt   NUMBER;
    v_mae_lin NUMBER;
    v_mae_ma  NUMBER;
    v_pred   NUMBER;
    v_ma     NUMBER;
    v_last   NUMBER;
    v_label  VARCHAR2(7);
    v_best   VARCHAR2(12);
    v_done   PLS_INTEGER := 0;
    v_lin_wins PLS_INTEGER := 0;
    v_sum_lin NUMBER := 0;
    v_sum_ma  NUMBER := 0;
  BEGIN
    sec_pkg.check_access(p_user_id, 'RUN_FORECAST');
    DELETE FROM forecasts;

    FOR c IN (SELECT corridor_id FROM corridors ORDER BY corridor_id) LOOP
      x.DELETE; y.DELETE;

      -- CURSOR FOR LOOP builds the quarterly series of this corridor
      n := 0;
      FOR s IN (SELECT p.period_index, AVG(q.total_cost1_pct) AS avg_cost
                  FROM price_quotes q JOIN periods p ON p.period_code = q.period_code
                 WHERE q.corridor_id = c.corridor_id
                 GROUP BY p.period_index
                 ORDER BY p.period_index) LOOP
        n := n + 1;
        IF n = 1 THEN v_x0 := s.period_index; END IF;
        x(n) := s.period_index - v_x0;
        y(n) := s.avg_cost;
      END LOOP;

      CONTINUE WHEN n < c_min_obs;

      -- ---- backtest on the last 4 known quarters ----
      fit_line(x, y, 1, n - c_holdout, v_slope, v_icpt);
      v_mae_lin := 0; v_mae_ma := 0;
      FOR k IN n - c_holdout + 1 .. n LOOP
        v_mae_lin := v_mae_lin + ABS((v_icpt + v_slope * x(k)) - y(k));
        v_mae_ma  := v_mae_ma  + ABS(avg_of(y, k - 4, k - 1) - y(k));
      END LOOP;
      v_mae_lin := v_mae_lin / c_holdout;
      v_mae_ma  := v_mae_ma  / c_holdout;
      v_best := CASE WHEN v_mae_lin < v_mae_ma THEN 'LINEAR' ELSE 'MOVING_AVG' END;

      -- ---- final models on all quarters, next 2 quarters ----
      fit_line(x, y, 1, n, v_slope, v_icpt);
      -- values are prepared in variables first: private functions and
      -- collections cannot be used directly inside an SQL statement
      v_ma   := ROUND(avg_of(y, n - 3, n), 2);
      v_last := ROUND(y(n), 2);
      FOR h IN 1 .. 2 LOOP
        v_pred  := ROUND(GREATEST(v_icpt + v_slope * (x(n) + h), 0), 2);
        v_label := period_label(v_x0 + x(n) + h);

        INSERT INTO forecasts (corridor_id, target_period, method, predicted_cost_pct,
                               backtest_mae, last_actual_pct, is_best)
        VALUES (c.corridor_id, v_label, 'LINEAR', v_pred,
                ROUND(v_mae_lin, 3), v_last, CASE v_best WHEN 'LINEAR' THEN 'Y' ELSE 'N' END);

        INSERT INTO forecasts (corridor_id, target_period, method, predicted_cost_pct,
                               backtest_mae, last_actual_pct, is_best)
        VALUES (c.corridor_id, v_label, 'MOVING_AVG', v_ma,
                ROUND(v_mae_ma, 3), v_last, CASE v_best WHEN 'MOVING_AVG' THEN 'Y' ELSE 'N' END);
      END LOOP;

      v_done    := v_done + 1;
      v_sum_lin := v_sum_lin + v_mae_lin;
      v_sum_ma  := v_sum_ma + v_mae_ma;
      IF v_best = 'LINEAR' THEN v_lin_wins := v_lin_wins + 1; END IF;
    END LOOP;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Forecasts made for ' || v_done || ' corridors.');
    IF v_done > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Average backtest error  LINEAR    : ' || TO_CHAR(v_sum_lin / v_done, 'FM990.000') || ' points');
      DBMS_OUTPUT.PUT_LINE('Average backtest error  MOVING_AVG: ' || TO_CHAR(v_sum_ma / v_done, 'FM990.000') || ' points');
      DBMS_OUTPUT.PUT_LINE('LINEAR best on ' || v_lin_wins || ' corridors, MOVING_AVG best on ' ||
                           (v_done - v_lin_wins) || '.');
    END IF;
  END run_all;

  PROCEDURE summary(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_TRENDS');
    OPEN o_rc FOR
      SELECT method,
             COUNT(DISTINCT corridor_id) AS corridors,
             ROUND(AVG(backtest_mae), 3) AS avg_mae_points,
             SUM(CASE WHEN is_best = 'Y' THEN 1 ELSE 0 END) / 2 AS times_best
        FROM forecasts
       GROUP BY method;
  END summary;

END forecast_pkg;
/

PROMPT 06_forecast_pkg.sql finished.
