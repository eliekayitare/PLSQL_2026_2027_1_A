-- 14_predictions.sql
-- Step 7.1: predict 2026 imports for every product Rwanda imports and also exports.
--   Method 1 LINEAR_TREND : best straight line through the yearly imports, extended one year.
--   Method 2 AVG_GROWTH   : average yearly growth of the last 3 years, applied to the last year.
-- The methods are compared honestly: for each test year 2023, 2024 and 2025, each method only
-- sees the years before it, predicts that year, and the error against the real value is measured
-- (mean absolute percentage error). The method with the smaller error is used for that product.
-- A warning is raised when the chosen prediction is more than 10% above the last actual year.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

------------------------------------------------------------------------------
-- 1. 2026 is a future year (is_actual = 'N'), and the table that stores the predictions
------------------------------------------------------------------------------
INSERT INTO periods (period_year, ref_period_id, is_actual) VALUES (2026, NULL, 'N');
COMMIT;

CREATE TABLE predictions (
  prediction_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
  hs_code         VARCHAR2(4)   CONSTRAINT nn_pr_product NOT NULL
                                CONSTRAINT fk_pr_product REFERENCES products (hs_code),
  target_year     NUMBER(4)     CONSTRAINT nn_pr_year NOT NULL
                                CONSTRAINT fk_pr_year REFERENCES periods (period_year),
  method          VARCHAR2(20)  CONSTRAINT nn_pr_method NOT NULL
                                CONSTRAINT ck_pr_method CHECK (method IN ('LINEAR_TREND', 'AVG_GROWTH')),
  predicted_usd   NUMBER(18,3)  CONSTRAINT ck_pr_value CHECK (predicted_usd >= 0),  -- NULL if the method cannot apply
  test_error_pct  NUMBER(12,2),                                                   -- error on 2023-2025
  is_best         CHAR(1)       DEFAULT 'N' CONSTRAINT ck_pr_best CHECK (is_best IN ('Y', 'N')),
  last_actual_usd NUMBER(18,3),                                                   -- imports in 2025
  change_pct      NUMBER(14,1),
  warning         CHAR(1)       DEFAULT 'N' CONSTRAINT ck_pr_warning CHECK (warning IN ('Y', 'N')),
  created_at      DATE          DEFAULT SYSDATE CONSTRAINT nn_pr_created NOT NULL,
  CONSTRAINT uq_predictions UNIQUE (hs_code, target_year, method)
);

------------------------------------------------------------------------------
-- 2. PREDICT_PKG specification
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE predict_pkg AS
  c_target_year CONSTANT PLS_INTEGER := 2026;
  c_warn_pct    CONSTANT NUMBER      := 10;   -- warn when the prediction is more than 10% above 2025
  c_min_years   CONSTANT PLS_INTEGER := 5;    -- a product needs imports in at least 5 years

  -- Computes and stores all predictions. Only the database manager may run it.
  PROCEDURE run_predictions (p_username IN app_users.username%TYPE);
END predict_pkg;
/

------------------------------------------------------------------------------
-- 3. PREDICT_PKG body
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY predict_pkg AS

  c_first      CONSTANT PLS_INTEGER := load_pkg.c_first_year;   -- 2014
  c_last       CONSTANT PLS_INTEGER := load_pkg.c_last_year;    -- 2025
  c_test_first CONSTANT PLS_INTEGER := c_last - 2;              -- test years 2023, 2024, 2025

  -- Imports of one product, indexed by year (a year with no imports is missing = 0)
  TYPE t_series IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  TYPE r_pred IS RECORD (
    hs_code VARCHAR2(4), method VARCHAR2(20), predicted NUMBER, test_error NUMBER,
    is_best CHAR(1), last_actual NUMBER, change_pct NUMBER, warning CHAR(1));
  TYPE t_pred_tab IS TABLE OF r_pred INDEX BY PLS_INTEGER;

  g_rows t_pred_tab;   -- predictions waiting to be inserted with FORALL

  FUNCTION val (p_s IN t_series, p_year IN PLS_INTEGER) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN p_s.EXISTS(p_year) THEN p_s(p_year) ELSE 0 END;
  END val;

  -- Method 1: least-squares line through the years p_from..p_to, read at p_target
  FUNCTION linear_trend (p_s IN t_series, p_from IN PLS_INTEGER, p_to IN PLS_INTEGER,
                         p_target IN PLS_INTEGER) RETURN NUMBER IS
    n NUMBER := 0; sx NUMBER := 0; sy NUMBER := 0; sxy NUMBER := 0; sxx NUMBER := 0;
    x NUMBER; y NUMBER; slope NUMBER; intercept NUMBER;
  BEGIN
    FOR yr IN p_from .. p_to LOOP
      x := yr - 2000;  y := val(p_s, yr);
      n := n + 1; sx := sx + x; sy := sy + y; sxy := sxy + x * y; sxx := sxx + x * x;
    END LOOP;
    slope     := (n * sxy - sx * sy) / (n * sxx - sx * sx);
    intercept := (sy - slope * sx) / n;
    RETURN GREATEST(0, intercept + slope * (p_target - 2000));   -- imports cannot be negative
  END linear_trend;

  -- Method 2: average growth of the 3 years up to p_last, applied to p_last (predicts p_last + 1).
  -- Returns NULL when a growth rate cannot be calculated (a year with no imports).
  FUNCTION avg_growth (p_s IN t_series, p_last IN PLS_INTEGER) RETURN NUMBER IS
    v0 NUMBER := val(p_s, p_last - 3);  v1 NUMBER := val(p_s, p_last - 2);
    v2 NUMBER := val(p_s, p_last - 1);  v3 NUMBER := val(p_s, p_last);
    g  NUMBER;
  BEGIN
    IF v0 = 0 OR v1 = 0 OR v2 = 0 THEN
      RETURN NULL;
    END IF;
    g := ((v1 / v0 - 1) + (v2 / v1 - 1) + (v3 / v2 - 1)) / 3;
    RETURN GREATEST(0, v3 * (1 + g));
  END avg_growth;

  -- Honest test: predict each test year using only the years before it.
  -- Returns the mean absolute percentage error, or NULL if no year could be tested.
  FUNCTION test_error (p_s IN t_series, p_method IN VARCHAR2) RETURN NUMBER IS
    l_pred NUMBER; l_actual NUMBER; l_sum NUMBER := 0; l_cnt PLS_INTEGER := 0;
  BEGIN
    FOR yr IN c_test_first .. c_last LOOP
      l_pred := CASE p_method
                  WHEN 'LINEAR_TREND' THEN linear_trend(p_s, c_first, yr - 1, yr)
                  ELSE avg_growth(p_s, yr - 1)
                END;
      l_actual := val(p_s, yr);
      IF l_pred IS NOT NULL AND l_actual > 0 THEN
        l_sum := l_sum + ABS(l_pred - l_actual) / l_actual * 100;
        l_cnt := l_cnt + 1;
      END IF;
    END LOOP;
    RETURN CASE WHEN l_cnt = 0 THEN NULL ELSE l_sum / l_cnt END;
  END test_error;

  -- Both methods for one product; queues two rows in g_rows
  PROCEDURE predict_product (p_hs IN VARCHAR2, p_s IN t_series) IS
    l_years   PLS_INTEGER := 0;
    l_last    NUMBER := val(p_s, c_last);
    l_lin     NUMBER;  l_lin_err NUMBER;
    l_gro     NUMBER;  l_gro_err NUMBER;
    l_best    VARCHAR2(20);
    l_best_v  NUMBER;
    l_change  NUMBER;
    i         PLS_INTEGER;
  BEGIN
    FOR yr IN c_first .. c_last LOOP
      IF val(p_s, yr) > 0 THEN l_years := l_years + 1; END IF;
    END LOOP;
    IF l_years < c_min_years OR l_last = 0 THEN
      RETURN;   -- not enough history, or no imports in 2025: no prediction
    END IF;

    l_lin := linear_trend(p_s, c_first, c_last, c_target_year);  l_lin_err := test_error(p_s, 'LINEAR_TREND');
    l_gro := avg_growth(p_s, c_last);                            l_gro_err := test_error(p_s, 'AVG_GROWTH');

    -- The method with the smaller test error wins; a method that could not be tested loses
    IF l_gro IS NULL OR l_gro_err IS NULL THEN
      l_best := 'LINEAR_TREND';
    ELSIF l_lin_err IS NULL OR l_gro_err <= l_lin_err THEN
      l_best := 'AVG_GROWTH';
    ELSE
      l_best := 'LINEAR_TREND';
    END IF;
    l_best_v := CASE l_best WHEN 'LINEAR_TREND' THEN l_lin ELSE l_gro END;
    l_change := (l_best_v - l_last) / l_last * 100;

    FOR m IN 1 .. 2 LOOP
      i := g_rows.COUNT + 1;
      g_rows(i).hs_code     := p_hs;
      g_rows(i).method      := CASE m WHEN 1 THEN 'LINEAR_TREND' ELSE 'AVG_GROWTH' END;
      g_rows(i).predicted   := CASE m WHEN 1 THEN l_lin ELSE l_gro END;
      g_rows(i).test_error  := CASE m WHEN 1 THEN l_lin_err ELSE l_gro_err END;
      g_rows(i).is_best     := CASE WHEN g_rows(i).method = l_best THEN 'Y' ELSE 'N' END;
      g_rows(i).last_actual := l_last;
      g_rows(i).change_pct  := CASE WHEN g_rows(i).predicted IS NOT NULL
                                    THEN (g_rows(i).predicted - l_last) / l_last * 100 END;
      g_rows(i).warning     := CASE WHEN g_rows(i).is_best = 'Y' AND l_change > c_warn_pct
                                    THEN 'Y' ELSE 'N' END;
    END LOOP;
  END predict_product;

  PROCEDURE run_predictions (p_username IN app_users.username%TYPE) IS
    CURSOR c_imports IS
      SELECT hs_code, period_year, SUM(trade_value_usd) AS imports
      FROM   trade_records
      WHERE  flow_code = 'M'
      AND    hs_code IN (SELECT hs_code FROM trade_records WHERE flow_code = 'X')   -- rule 3
      GROUP  BY hs_code, period_year
      ORDER  BY hs_code, period_year;
    TYPE t_rows IS TABLE OF c_imports%ROWTYPE INDEX BY PLS_INTEGER;
    l_rows     t_rows;
    l_series   t_series;
    l_current  VARCHAR2(4);
    l_user_id  NUMBER;
    l_products NUMBER; l_lin_wins NUMBER; l_gro_wins NUMBER; l_warnings NUMBER;
    l_lin_avg  NUMBER; l_gro_avg  NUMBER;   -- medians: a few tiny, erratic products have huge % errors
  BEGIN
    l_user_id := access_pkg.require_role(p_username, 'DATABASE_MANAGER');

    DELETE FROM predictions WHERE target_year = c_target_year;   -- replace any earlier run
    g_rows.DELETE;

    -- Read every product's yearly imports in one go, then build one series per product
    OPEN c_imports;
    FETCH c_imports BULK COLLECT INTO l_rows;
    CLOSE c_imports;

    FOR i IN 1 .. l_rows.COUNT LOOP
      IF l_current IS NOT NULL AND l_rows(i).hs_code <> l_current THEN
        predict_product(l_current, l_series);
        l_series.DELETE;
      END IF;
      l_current := l_rows(i).hs_code;
      l_series(l_rows(i).period_year) := l_rows(i).imports;
    END LOOP;
    IF l_current IS NOT NULL THEN
      predict_product(l_current, l_series);
    END IF;

    FORALL i IN 1 .. g_rows.COUNT
      INSERT INTO predictions (hs_code, target_year, method, predicted_usd, test_error_pct,
                               is_best, last_actual_usd, change_pct, warning)
      VALUES (g_rows(i).hs_code, c_target_year, g_rows(i).method, g_rows(i).predicted,
              g_rows(i).test_error, g_rows(i).is_best, g_rows(i).last_actual,
              g_rows(i).change_pct, g_rows(i).warning);

    SELECT COUNT(DISTINCT hs_code),
           SUM(CASE WHEN is_best = 'Y' AND method = 'LINEAR_TREND' THEN 1 ELSE 0 END),
           SUM(CASE WHEN is_best = 'Y' AND method = 'AVG_GROWTH'   THEN 1 ELSE 0 END),
           SUM(CASE WHEN warning = 'Y' THEN 1 ELSE 0 END),
           MEDIAN(CASE WHEN method = 'LINEAR_TREND' THEN test_error_pct END),
           MEDIAN(CASE WHEN method = 'AVG_GROWTH'   THEN test_error_pct END)
    INTO   l_products, l_lin_wins, l_gro_wins, l_warnings, l_lin_avg, l_gro_avg
    FROM   predictions
    WHERE  target_year = c_target_year;

    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (l_user_id, 'PREDICTIONS', 'INSERT', 'target_year=' || c_target_year,
            l_products || ' products predicted; linear trend best for ' || l_lin_wins ||
            ', average growth best for ' || l_gro_wins || '; ' || l_warnings || ' warnings');
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('=========== PREDICTIONS FOR ' || c_target_year || ' ===========');
    DBMS_OUTPUT.PUT_LINE('Products predicted          : ' || l_products);
    DBMS_OUTPUT.PUT_LINE('Linear trend chosen for     : ' || l_lin_wins);
    DBMS_OUTPUT.PUT_LINE('Average growth chosen for   : ' || l_gro_wins);
    DBMS_OUTPUT.PUT_LINE('Median test error, linear   : ' || ROUND(l_lin_avg, 1) || '%');
    DBMS_OUTPUT.PUT_LINE('Median test error, growth   : ' || ROUND(l_gro_avg, 1) || '%');
    DBMS_OUTPUT.PUT_LINE('Warnings (> ' || c_warn_pct || '% above ' || c_last || ') : ' || l_warnings);
  END run_predictions;

END predict_pkg;
/

SHOW ERRORS PACKAGE predict_pkg
SHOW ERRORS PACKAGE BODY predict_pkg

------------------------------------------------------------------------------
-- 4. View for the chatbot and the notebook: one row per product, best prediction first,
--    both methods side by side, and the 10 highlighted products
--    (largest 2025 imports, gold 7108 and petroleum oils 2710 left out: they mostly pass through)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_import_predictions AS
SELECT b.target_year,
       b.hs_code,
       n.product_name,
       ROUND(b.last_actual_usd)                 AS last_actual_usd,
       b.method                                 AS best_method,
       ROUND(b.predicted_usd)                   AS predicted_usd,
       b.change_pct,
       b.warning,
       ROUND(l.predicted_usd)                   AS linear_trend_usd,
       l.test_error_pct                         AS linear_trend_error_pct,
       ROUND(g.predicted_usd)                   AS avg_growth_usd,
       g.test_error_pct                         AS avg_growth_error_pct,
       CASE WHEN b.hs_code NOT IN ('7108', '2710')
             AND RANK() OVER (ORDER BY CASE WHEN b.hs_code IN ('7108', '2710') THEN -1
                                            ELSE b.last_actual_usd END DESC) <= 10
            THEN 'Y' ELSE 'N' END               AS highlighted
FROM   predictions b
JOIN   predictions l ON l.hs_code = b.hs_code AND l.target_year = b.target_year AND l.method = 'LINEAR_TREND'
JOIN   predictions g ON g.hs_code = b.hs_code AND g.target_year = b.target_year AND g.method = 'AVG_GROWTH'
LEFT JOIN v_product_names n ON n.hs_code = b.hs_code
WHERE  b.is_best = 'Y';

------------------------------------------------------------------------------
-- 5. Run it: first a refused attempt (role check), then the database manager
------------------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

EXEC predict_pkg.run_predictions('policy1');
EXEC predict_pkg.run_predictions('dbmanager');

PROMPT ===== The 10 highlighted products =====
SELECT hs_code, SUBSTR(product_name, 1, 40) AS product, last_actual_usd, best_method,
       predicted_usd, change_pct, warning,
       linear_trend_error_pct AS lin_err, avg_growth_error_pct AS gro_err
FROM   v_import_predictions
WHERE  highlighted = 'Y'
ORDER  BY last_actual_usd DESC;
