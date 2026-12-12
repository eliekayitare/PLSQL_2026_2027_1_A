-- 12_forecast_pkg.sql
-- Purpose: predict each month two ways and compare the errors (MAE).
-- Run as TRADE_APP.

CREATE OR REPLACE PACKAGE forecast_pkg AS
PROCEDURE run_forecast(p_series_id NUMBER);
END forecast_pkg;
/

CREATE OR REPLACE PACKAGE BODY forecast_pkg AS
PROCEDURE run_forecast(p_series_id NUMBER) IS
v_n NUMBER;
v_best VARCHAR2(30);
BEGIN
SELECT COUNT(*) INTO v_n FROM trade_record
WHERE series_id = p_series_id AND status <> 'No Data';
IF v_n < 15 THEN
RAISE_APPLICATION_ERROR(-20030,
'Forecast needs at least 15 months of data; series ' || p_series_id || ' has ' || v_n);
END IF;
DELETE FROM forecast WHERE series_id = p_series_id;
INSERT INTO forecast (forecast_id, series_id, month_start, method, predicted_value)
SELECT seq_forecast.NEXTVAL, p_series_id, f.month_start, f.method, f.predicted
FROM (WITH base AS (SELECT month_start, trade_value AS actual, MONTHS_BETWEEN(month_start,
FIRST_VALUE(month_start) OVER (ORDER BY month_start)) AS x,
ROW_NUMBER() OVER (ORDER BY month_start) AS rn
FROM trade_record WHERE series_id = p_series_id AND status <> 'No Data'), calc AS (
SELECT month_start, actual, x, rn, AVG(actual) OVER (ORDER BY month_start
ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING) AS ma,
REGR_SLOPE(actual, x) OVER (ORDER BY month_start
ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS slope,
REGR_INTERCEPT(actual, x) OVER (ORDER BY month_start
ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS icpt FROM base)
SELECT month_start, 'Moving Average' AS method, ma AS predicted
FROM calc WHERE rn > 12
UNION ALL
SELECT month_start, 'Linear Regression', GREATEST(0, icpt + slope * x)
FROM calc WHERE rn > 12) f;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Series ' || p_series_id || ': prediction error by method');
FOR r IN (SELECT f.method, COUNT(*) AS n, ROUND(AVG(ABS(f.predicted_value - t.trade_value)), 1) AS mae
FROM forecast f JOIN trade_record t ON t.series_id = f.series_id AND t.month_start = f.month_start
WHERE f.series_id = p_series_id GROUP BY f.method ORDER BY mae) LOOP
IF v_best IS NULL THEN v_best := r.method; END IF;
DBMS_OUTPUT.PUT_LINE(' ' || RPAD(r.method, 18) || ' months=' || r.n || '  MAE=' || r.mae);
END LOOP;
DBMS_OUTPUT.PUT_LINE('Best method (lowest MAE): ' || v_best);
END run_forecast;
END forecast_pkg;
/

