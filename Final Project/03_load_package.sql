-- ===========================================================
-- 03_load_package.sql
-- Run as FOOD_AFFORD (connection FOOD_AFFORD_PROJECT) with F5.
-- Moves data from stg_wfp_price into the clean tables.
--
-- CLEANING DECISIONS 
--  1. Missing or invalid date            -> REJECT  (INVALID_DATE)
--  2. Date in the future                 -> REJECT  (FUTURE_DATE)
--  3. Missing market or commodity id     -> REJECT  (MISSING_KEY)
--  4. Price not a number                 -> REJECT  (INVALID_PRICE)
--  5. Price zero or negative             -> REJECT  (NON_POSITIVE_PRICE)
--  6. Unit not in unit_of_measure        -> REJECT  (UNKNOWN_UNIT)
--  7. Currency other than RWF            -> REJECT  (BAD_CURRENCY)
--  8. Price type not Retail/Wholesale    -> REJECT  (BAD_PRICETYPE)
--  9. Missing price flag                 -> REJECT  (MISSING_FLAG)
-- 10. Duplicate (market, commodity, unit, date, type)
--                                        -> REJECT  (DUPLICATE, caught by the unique key)
-- 11. Market not loaded (no district)    -> REJECT  (FK_VIOLATION)
-- 11b. Extreme outlier: more than EXTREME_OUTLIER_FACTOR (10) x median or below median / 10
--                                        -> REJECT  (EXTREME_OUTLIER, a clear data error)
-- 12. Outlier: price > factor x median or < median / factor
--     (median per commodity and unit; factor from system_setting)
--                                        -> LOAD but flag PENDING_REVIEW
--     (outliers may be real shocks, so they are not deleted; an Analyst decides)
-- 13. Different units (KG, L, Unit, Sack) -> kept as they are; the normalised
--     price per base unit is stored in norm_price_rwf. Only units marked
--     usable_in_basket = 'Y' are used for basket cost later.
-- Rejected rows are never lost: they are stored in rejected_row with the reason.
-- ===========================================================

-- Helper usable inside SQL: returns NULL instead of an error when text is not a number
CREATE OR REPLACE FUNCTION fn_safe_number (p IN VARCHAR2) RETURN NUMBER DETERMINISTIC IS
BEGIN
  RETURN TO_NUMBER(TRIM(p));
EXCEPTION
  WHEN OTHERS THEN RETURN NULL;
END fn_safe_number;
/

CREATE OR REPLACE PACKAGE pkg_data_load AS
  PROCEDURE load_reference_data;
  PROCEDURE load_prices (p_batch_size IN PLS_INTEGER DEFAULT 5000);
  PROCEDURE print_report (p_load_id IN NUMBER DEFAULT NULL);
  PROCEDURE run_full_load;
  PROCEDURE reset_loaded_data;     -- development only: empties loaded prices and logs
END pkg_data_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_data_load AS

  ---------------------------------------------------------------
  -- Reference tables: set-based inserts (safe to run more than once)
  ---------------------------------------------------------------
  PROCEDURE load_reference_data IS
  BEGIN
    INSERT INTO region (region_name)
    SELECT DISTINCT TRIM(s.admin1)
    FROM   stg_wfp_price s
    WHERE  TRIM(s.admin1) IS NOT NULL
    AND    NOT EXISTS (SELECT 1 FROM region r WHERE r.region_name = TRIM(s.admin1));

    INSERT INTO district (region_id, district_name)
    SELECT DISTINCT r.region_id, TRIM(s.admin2)
    FROM   stg_wfp_price s
    JOIN   region r ON r.region_name = TRIM(s.admin1)
    WHERE  TRIM(s.admin2) IS NOT NULL
    AND    NOT EXISTS (SELECT 1 FROM district d
                       WHERE d.region_id = r.region_id
                       AND   d.district_name = TRIM(s.admin2));

    INSERT INTO food_category (category_name)
    SELECT DISTINCT TRIM(s.category)
    FROM   stg_wfp_price s
    WHERE  TRIM(s.category) IS NOT NULL
    AND    NOT EXISTS (SELECT 1 FROM food_category c WHERE c.category_name = TRIM(s.category));

    INSERT INTO market (market_id, district_id, market_name, latitude, longitude)
    SELECT m.market_id, d.district_id, m.market_name,
           CASE WHEN m.lat BETWEEN -90  AND 90  THEN m.lat END,
           CASE WHEN m.lon BETWEEN -180 AND 180 THEN m.lon END
    FROM (
           SELECT fn_safe_number(market_id) AS market_id,
                  MIN(TRIM(market)) AS market_name,
                  MIN(TRIM(admin1)) AS a1,
                  MIN(TRIM(admin2)) AS a2,
                  ROUND(AVG(fn_safe_number(latitude)), 5) AS lat,
                  ROUND(AVG(fn_safe_number(longitude)), 5) AS lon
           FROM   stg_wfp_price
           WHERE  fn_safe_number(market_id) IS NOT NULL
           GROUP  BY fn_safe_number(market_id)
         ) m
    JOIN   region   r ON r.region_name = m.a1
    JOIN   district d ON d.region_id = r.region_id AND d.district_name = m.a2
    WHERE  NOT EXISTS (SELECT 1 FROM market x WHERE x.market_id = m.market_id);

    INSERT INTO commodity (commodity_id, category_id, commodity_name)
    SELECT c.commodity_id, fc.category_id, c.commodity_name
    FROM (
           SELECT fn_safe_number(commodity_id) AS commodity_id,
                  MIN(TRIM(commodity)) AS commodity_name,
                  MIN(TRIM(category))  AS category_name
           FROM   stg_wfp_price
           WHERE  fn_safe_number(commodity_id) IS NOT NULL
           GROUP  BY fn_safe_number(commodity_id)
         ) c
    JOIN   food_category fc ON fc.category_name = c.category_name
    WHERE  NOT EXISTS (SELECT 1 FROM commodity x WHERE x.commodity_id = c.commodity_id);

    COMMIT;
  END load_reference_data;

  ---------------------------------------------------------------
  -- Prices: BULK COLLECT (read in batches) + FORALL (write in batches)
  ---------------------------------------------------------------
  PROCEDURE load_prices (p_batch_size IN PLS_INTEGER DEFAULT 5000) IS
    CURSOR c_stg IS SELECT * FROM stg_wfp_price;
    TYPE t_stg IS TABLE OF c_stg%ROWTYPE;
    l_rows t_stg;

    TYPE t_good_rec IS RECORD (
      market_id NUMBER, commodity_id NUMBER, unit_id NUMBER, price_date DATE,
      price_type VARCHAR2(10), price_flag VARCHAR2(20), price_rwf NUMBER,
      price_usd NUMBER, norm_price NUMBER, review_status VARCHAR2(15),
      raw_txt VARCHAR2(1000));
    TYPE t_good IS TABLE OF t_good_rec INDEX BY PLS_INTEGER;
    l_good t_good;
    l_gn   PLS_INTEGER := 0;

    TYPE t_bad_rec IS RECORD (raw_txt VARCHAR2(1000), code VARCHAR2(30), txt VARCHAR2(300));
    TYPE t_bad IS TABLE OF t_bad_rec INDEX BY PLS_INTEGER;
    l_bad t_bad;
    l_bn  PLS_INTEGER := 0;

    TYPE t_median IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
    l_median t_median;
    TYPE t_unit_map IS TABLE OF unit_of_measure%ROWTYPE INDEX BY VARCHAR2(10);
    l_units t_unit_map;

    e_dml_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_dml_errors, -24381);

    l_load_id  NUMBER;
    l_factor   NUMBER;
    l_ext      NUMBER;
    l_read     NUMBER := 0;
    l_loaded   NUMBER := 0;
    l_rejected NUMBER := 0;
    l_flagged  NUMBER := 0;

    l_code VARCHAR2(30);
    l_txt  VARCHAR2(300);
    l_date DATE;
    l_mid  NUMBER;
    l_cid  NUMBER;
    l_price NUMBER;
    l_unit  VARCHAR2(10);
    l_key   VARCHAR2(40);
    l_status VARCHAR2(15);
    l_fail  PLS_INTEGER;
    idx     PLS_INTEGER;
    ec      PLS_INTEGER;

    -- helpers: return NULL instead of raising when text is not a number or date
    FUNCTION to_num (p IN VARCHAR2) RETURN NUMBER IS
    BEGIN
      RETURN TO_NUMBER(TRIM(p));
    EXCEPTION WHEN OTHERS THEN RETURN NULL;
    END;

    FUNCTION to_dt (p IN VARCHAR2) RETURN DATE IS
    BEGIN
      RETURN TO_DATE(TRIM(p), 'YYYY-MM-DD');
    EXCEPTION WHEN OTHERS THEN RETURN NULL;
    END;

    FUNCTION raw_of (r IN c_stg%ROWTYPE) RETURN VARCHAR2 IS
    BEGIN
      RETURN SUBSTR(r.price_date||','||r.admin1||','||r.admin2||','||r.market||','||
                    r.market_id||','||r.latitude||','||r.longitude||','||r.category||','||
                    r.commodity||','||r.commodity_id||','||r.unit||','||r.priceflag||','||
                    r.pricetype||','||r.currency||','||r.price||','||r.usdprice, 1, 1000);
    END;

    PROCEDURE add_reject (p_raw IN VARCHAR2, p_code IN VARCHAR2, p_txt IN VARCHAR2) IS
    BEGIN
      l_bn := l_bn + 1;
      l_bad(l_bn).raw_txt  := p_raw;
      l_bad(l_bn).code := p_code;
      l_bad(l_bn).txt  := p_txt;
    END;

    PROCEDURE flush_good IS
    BEGIN
      IF l_gn = 0 THEN RETURN; END IF;
      l_fail := 0;
      BEGIN
        FORALL i IN 1 .. l_gn SAVE EXCEPTIONS
          INSERT INTO price_record
            (market_id, commodity_id, unit_id, price_date, price_type, price_flag,
             price_rwf, price_usd, norm_price_rwf, review_status)
          VALUES
            (l_good(i).market_id, l_good(i).commodity_id, l_good(i).unit_id,
             l_good(i).price_date, l_good(i).price_type, l_good(i).price_flag,
             l_good(i).price_rwf, l_good(i).price_usd, l_good(i).norm_price,
             l_good(i).review_status);
      EXCEPTION
        WHEN e_dml_errors THEN
          l_fail := SQL%BULK_EXCEPTIONS.COUNT;
          FOR j IN 1 .. l_fail LOOP
            idx := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
            ec  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            add_reject(l_good(idx).raw_txt,
                       CASE ec WHEN 1 THEN 'DUPLICATE'
                               WHEN 2291 THEN 'FK_VIOLATION'
                               ELSE 'DB_ERROR' END,
                       SUBSTR(SQLERRM(-ec), 1, 300));
          END LOOP;
      END;
      l_loaded := l_loaded + l_gn - l_fail;
      l_gn := 0;
      l_good.DELETE;
    END flush_good;

    PROCEDURE flush_bad IS
    BEGIN
      IF l_bn = 0 THEN RETURN; END IF;
      FORALL i IN 1 .. l_bn
        INSERT INTO rejected_row (load_id, raw_data, reason_code, reason_text)
        VALUES (l_load_id, l_bad(i).raw_txt, l_bad(i).code, l_bad(i).txt);
      l_rejected := l_rejected + l_bn;
      l_bn := 0;
      l_bad.DELETE;
    END flush_bad;

  BEGIN
    -- settings and lookups
    SELECT setting_value INTO l_factor FROM system_setting WHERE setting_key = 'OUTLIER_FACTOR';
    SELECT setting_value INTO l_ext    FROM system_setting WHERE setting_key = 'EXTREME_OUTLIER_FACTOR';

    FOR u IN (SELECT * FROM unit_of_measure) LOOP
      l_units(u.unit_code) := u;
    END LOOP;

    -- median price per commodity and unit, used to flag outliers
    FOR m IN (SELECT fn_safe_number(commodity_id) AS cid,
                     TRIM(unit) AS u,
                     MEDIAN(fn_safe_number(price)) AS med
              FROM   stg_wfp_price
              GROUP  BY fn_safe_number(commodity_id), TRIM(unit)) LOOP
      IF m.cid IS NOT NULL THEN
        l_median(m.cid || '|' || m.u) := m.med;
      END IF;
    END LOOP;

    -- start the load log
    INSERT INTO load_run (rows_read) VALUES (0) RETURNING load_id INTO l_load_id;
    COMMIT;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_rows LIMIT p_batch_size;
      EXIT WHEN l_rows.COUNT = 0;
      l_read := l_read + l_rows.COUNT;

      FOR i IN 1 .. l_rows.COUNT LOOP
        l_code := NULL;
        l_date  := to_dt(l_rows(i).price_date);
        l_mid   := to_num(l_rows(i).market_id);
        l_cid   := to_num(l_rows(i).commodity_id);
        l_price := to_num(l_rows(i).price);
        l_unit  := TRIM(l_rows(i).unit);

        IF l_date IS NULL THEN
          l_code := 'INVALID_DATE';  l_txt := 'Date missing or not in YYYY-MM-DD format';
        ELSIF l_date > TRUNC(SYSDATE) THEN
          l_code := 'FUTURE_DATE';   l_txt := 'Price date is in the future';
        ELSIF l_mid IS NULL OR l_cid IS NULL THEN
          l_code := 'MISSING_KEY';   l_txt := 'Market id or commodity id missing or not a number';
        ELSIF l_price IS NULL THEN
          l_code := 'INVALID_PRICE'; l_txt := 'Price is missing or not a number';
        ELSIF l_price <= 0 THEN
          l_code := 'NON_POSITIVE_PRICE'; l_txt := 'Price must be greater than 0';
        ELSIF l_unit IS NULL OR NOT l_units.EXISTS(l_unit) THEN
          l_code := 'UNKNOWN_UNIT';  l_txt := 'Unit not found in unit_of_measure: ' || l_unit;
        ELSIF NVL(TRIM(l_rows(i).currency), 'x') <> 'RWF' THEN
          l_code := 'BAD_CURRENCY';  l_txt := 'Currency must be RWF';
        ELSIF NVL(TRIM(l_rows(i).pricetype), 'x') NOT IN ('Retail', 'Wholesale') THEN
          l_code := 'BAD_PRICETYPE'; l_txt := 'Price type must be Retail or Wholesale';
        ELSIF TRIM(l_rows(i).priceflag) IS NULL THEN
          l_code := 'MISSING_FLAG';  l_txt := 'Price flag is missing';
        END IF;

        -- extreme outliers (far beyond the review band) are clear errors: reject, keep the reason
        IF l_code IS NULL THEN
          l_key := l_cid || '|' || l_unit;
          IF l_median.EXISTS(l_key) AND l_median(l_key) > 0 AND
             (l_price > l_ext * l_median(l_key) OR l_price < l_median(l_key) / l_ext) THEN
            l_code := 'EXTREME_OUTLIER';
            l_txt  := 'Price is more than ' || l_ext || ' times above or below the median for this commodity and unit';
          END IF;
        END IF;

        IF l_code IS NOT NULL THEN
          add_reject(raw_of(l_rows(i)), l_code, l_txt);
        ELSE
          -- outlier check: flag, do not reject
          l_status := 'VALID';
          l_key := l_cid || '|' || l_unit;
          IF l_median.EXISTS(l_key) AND l_median(l_key) > 0 THEN
            IF l_price > l_factor * l_median(l_key) OR l_price < l_median(l_key) / l_factor THEN
              l_status := 'PENDING_REVIEW';
            END IF;
          END IF;

          l_gn := l_gn + 1;
          l_good(l_gn).market_id     := l_mid;
          l_good(l_gn).commodity_id  := l_cid;
          l_good(l_gn).unit_id       := l_units(l_unit).unit_id;
          l_good(l_gn).price_date    := l_date;
          l_good(l_gn).price_type    := TRIM(l_rows(i).pricetype);
          l_good(l_gn).price_flag    := TRIM(l_rows(i).priceflag);
          l_good(l_gn).price_rwf     := l_price;
          l_good(l_gn).price_usd     := to_num(l_rows(i).usdprice);
          l_good(l_gn).norm_price    := l_price * l_units(l_unit).to_base_factor;
          l_good(l_gn).review_status := l_status;
          l_good(l_gn).raw_txt           := raw_of(l_rows(i));
        END IF;
      END LOOP;

      flush_good;   -- may add duplicate or key rejects
      flush_bad;
      COMMIT;
    END LOOP;
    CLOSE c_stg;

    SELECT COUNT(*) INTO l_flagged
    FROM   price_record
    WHERE  entered_by IS NULL AND review_status = 'PENDING_REVIEW';

    UPDATE load_run
    SET    finished_at = SYSTIMESTAMP, rows_read = l_read, rows_loaded = l_loaded,
           rows_rejected = l_rejected, rows_flagged = l_flagged
    WHERE  load_id = l_load_id;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Load finished. load_id = ' || l_load_id);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      RAISE_APPLICATION_ERROR(-20102, 'Price load failed: ' || SQLERRM);
  END load_prices;

  ---------------------------------------------------------------
  -- Report: what was read, loaded, rejected and why
  ---------------------------------------------------------------
  PROCEDURE print_report (p_load_id IN NUMBER DEFAULT NULL) IS
    l_run load_run%ROWTYPE;
  BEGIN
    IF p_load_id IS NULL THEN
      SELECT * INTO l_run FROM load_run
      WHERE load_id = (SELECT MAX(load_id) FROM load_run);
    ELSE
      SELECT * INTO l_run FROM load_run WHERE load_id = p_load_id;
    END IF;

    DBMS_OUTPUT.PUT_LINE('=========== DATA LOAD REPORT (load ' || l_run.load_id || ') ===========');
    DBMS_OUTPUT.PUT_LINE('Started        : ' || TO_CHAR(l_run.started_at,  'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Finished       : ' || TO_CHAR(l_run.finished_at, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Rows read      : ' || TO_CHAR(l_run.rows_read,     'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Rows loaded    : ' || TO_CHAR(l_run.rows_loaded,   'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Rows rejected  : ' || TO_CHAR(l_run.rows_rejected, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Loaded but flagged as outliers (PENDING_REVIEW): '
                         || TO_CHAR(l_run.rows_flagged, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('--- Rejected rows by reason ---');
    FOR r IN (SELECT reason_code, COUNT(*) AS n
              FROM   rejected_row WHERE load_id = l_run.load_id
              GROUP  BY reason_code ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.reason_code, 24) || TO_CHAR(r.n, 'FM999,999,999'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Check: loaded + rejected = '
                         || TO_CHAR(l_run.rows_loaded + l_run.rows_rejected, 'FM999,999,999')
                         || ' (should equal rows read)');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20103, 'No load run found. Run pkg_data_load.run_full_load first.');
  END print_report;

  ---------------------------------------------------------------
  PROCEDURE run_full_load IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM stg_wfp_price;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20101, 'Staging table is empty: check food_dir and the CSV file.');
    END IF;
    load_reference_data;
    load_prices;
    print_report;
  END run_full_load;

  ---------------------------------------------------------------
  -- DEVELOPMENT ONLY. Remove or restrict before the demo.
  PROCEDURE reset_loaded_data IS
  BEGIN
    DELETE FROM price_correction;
    DELETE FROM price_record;
    DELETE FROM rejected_row;
    DELETE FROM load_run;
    COMMIT;
  END reset_loaded_data;

END pkg_data_load;
/

SHOW ERRORS PACKAGE BODY pkg_data_load

SELECT level_code, COUNT(*) FROM basket_cost_monthly GROUP BY level_code ORDER BY level_code;
