-- ===========================================================
-- 08_basket.sql   
-- Basket, income reference, monthly basket cost, affordability index,
-- and the last two automatic actions:
--   T4  trg_bcm_jump_alert     CREATES an alert when basket cost rises > ALERT_JUMP_PCT
--   T5  trg_bcm_fill_afford    FILLS income, affordability % and level automatically
--
-- DATA SOURCES
--  Basket quantities: NISR EICV7 Methodological Note, Table 9.2 (adjusted kg or litres
--    per adult equivalent per day), x30 for one month. Only 7 of its main items that
--    exist in the WFP data since 2023 are used, so this is a STAPLE basket.
--    https://statistics.gov.rw/sites/default/files/documents/2025-07/EICV7_Methodological%20Note.pdf
--  Income reference: NISR EICV7 Poverty Profile, Table 5.3, median consumption per adult
--    equivalent per year by province, 2024 (Jan 2024 prices), divided by 12.
--    https://statistics.gov.rw/sites/default/files/documents/2025-04/EICV7_Poverty%20Profile.pdf
--
-- DECISIONS 
--  * Only Retail prices with review_status VALID in KG or L units are used.
--  * Monthly price per market = average of that month's prices.
--  * If a market lacks a price for an item in a month, the national median price for that
--    item and month is used; the month is kept only if at least MIN_BASKET_ITEMS items
--    have a real local price.
--  * The income reference (2024) applies to months from 2024 onwards only.
-- ===========================================================

-- ---------- 1. Extra columns and settings ----------
ALTER TABLE basket_cost_monthly ADD (prev_cost NUMBER(14,2), change_pct NUMBER(7,2));

INSERT INTO system_setting (setting_key, setting_value, description)
SELECT 'MIN_BASKET_ITEMS', 5, 'Minimum number of basket items with a real local price for a market-month'
FROM dual WHERE NOT EXISTS (SELECT 1 FROM system_setting WHERE setting_key = 'MIN_BASKET_ITEMS');

-- ---------- 2. Income reference (median consumption per adult per month) ----------
INSERT INTO income_reference (region_id, ref_year, monthly_income_rwf, source_name, source_url)
SELECT r.region_id, 2024, ROUND(v.yearly / 12, 2),
       'NISR EICV7 Poverty Profile, Table 5.3: median consumption per adult equivalent per year, 2024 (Jan 2024 prices)',
       'https://statistics.gov.rw/sites/default/files/documents/2025-04/EICV7_Poverty%20Profile.pdf'
FROM region r
JOIN (SELECT 'Kigali City' AS name, 1289000 AS yearly FROM dual UNION ALL
      SELECT 'Northern Province', 781000 FROM dual UNION ALL
      SELECT 'Eastern Province',  752000 FROM dual UNION ALL
      SELECT 'Southern Province', 662000 FROM dual UNION ALL
      SELECT 'Western Province',  646000 FROM dual) v ON v.name = r.region_name
WHERE NOT EXISTS (SELECT 1 FROM income_reference i WHERE i.region_id = r.region_id AND i.ref_year = 2024);

-- ---------- 3. The basket ----------
INSERT INTO basket (basket_name, basis_note, is_active, created_by)
SELECT 'NISR EICV7 staple basket',
       'Quantities per adult per month = NISR EICV7 Table 9.2 adjusted daily quantities x 30; 7 items available in WFP data since 2023.',
       'Y', u.user_id
FROM app_user u
WHERE u.username = 'admin'
AND NOT EXISTS (SELECT 1 FROM basket WHERE basket_name = 'NISR EICV7 staple basket');

INSERT INTO basket_item (basket_id, commodity_id, qty_per_month)
SELECT b.basket_id, c.commodity_id, v.qty
FROM basket b
JOIN (SELECT 'Potatoes (Irish)' AS name, 5.13 AS qty FROM dual UNION ALL
      SELECT 'Bananas',      4.50 FROM dual UNION ALL
      SELECT 'Beans (dry)',  3.93 FROM dual UNION ALL
      SELECT 'Cassava',      2.64 FROM dual UNION ALL
      SELECT 'Maize flour',  1.20 FROM dual UNION ALL
      SELECT 'Rice (local)', 1.14 FROM dual UNION ALL
      SELECT 'Oil',          0.27 FROM dual) v ON 1 = 1
JOIN commodity c ON c.commodity_name = v.name
WHERE b.basket_name = 'NISR EICV7 staple basket'
AND NOT EXISTS (SELECT 1 FROM basket_item bi WHERE bi.basket_id = b.basket_id AND bi.commodity_id = c.commodity_id);
COMMIT;

-- ---------- 4. T5: fill income, affordability % and level ----------
CREATE OR REPLACE TRIGGER trg_bcm_fill_afford
BEFORE INSERT OR UPDATE OF basket_cost ON basket_cost_monthly
FOR EACH ROW
DECLARE
  l_income NUMBER;
BEGIN
  BEGIN
    SELECT monthly_income_rwf INTO l_income
    FROM (SELECT i.monthly_income_rwf
          FROM   income_reference i
          JOIN   district d ON d.region_id = i.region_id
          JOIN   market   m ON m.district_id = d.district_id
          WHERE  m.market_id = :NEW.market_id
          AND    i.ref_year <= EXTRACT(YEAR FROM :NEW.month_start)
          ORDER  BY i.ref_year DESC)
    WHERE ROWNUM = 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN l_income := NULL;
  END;

  :NEW.income_rwf := l_income;
  IF l_income IS NOT NULL AND l_income > 0 THEN
    :NEW.afford_pct := ROUND(:NEW.basket_cost / l_income * 100, 2);
    BEGIN
      SELECT level_code INTO :NEW.level_code
      FROM   affordability_level
      WHERE  :NEW.afford_pct >= min_pct AND :NEW.afford_pct < max_pct;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN :NEW.level_code := NULL;
    END;
  ELSE
    :NEW.afford_pct := NULL;
    :NEW.level_code := NULL;
  END IF;
END trg_bcm_fill_afford;
/

-- ---------- 5. T4: alert when the basket cost jumps month on month ----------
CREATE OR REPLACE TRIGGER trg_bcm_jump_alert
AFTER INSERT OR UPDATE OF change_pct ON basket_cost_monthly
FOR EACH ROW
WHEN (NEW.change_pct IS NOT NULL)
DECLARE
  l_limit NUMBER;
  l_n     NUMBER;
BEGIN
  SELECT setting_value INTO l_limit FROM system_setting WHERE setting_key = 'ALERT_JUMP_PCT';
  IF :NEW.change_pct > l_limit THEN
    SELECT COUNT(*) INTO l_n FROM app_alert
    WHERE  market_id = :NEW.market_id AND month_start = :NEW.month_start AND alert_type = 'COST_JUMP';
    IF l_n = 0 THEN
      INSERT INTO app_alert (market_id, month_start, alert_type, message)
      VALUES (:NEW.market_id, :NEW.month_start, 'COST_JUMP',
              'Basket cost rose ' || :NEW.change_pct || '% in one month (from ' ||
              :NEW.prev_cost || ' to ' || :NEW.basket_cost || ' RWF per adult).');
    END IF;
  END IF;
END trg_bcm_jump_alert;
/

-- ---------- 6. Package: calculate costs, set threshold bands ----------
CREATE OR REPLACE PACKAGE pkg_basket AS
  PROCEDURE calc_costs (p_actor IN VARCHAR2,
                        p_from_month IN DATE DEFAULT DATE '2024-01-01',
                        p_to_month   IN DATE DEFAULT NULL);
  PROCEDURE set_thresholds (p_actor IN VARCHAR2, p_strained_from IN NUMBER, p_unaffordable_from IN NUMBER);
END pkg_basket;
/

CREATE OR REPLACE PACKAGE BODY pkg_basket AS

  PROCEDURE calc_costs (p_actor IN VARCHAR2,
                        p_from_month IN DATE DEFAULT DATE '2024-01-01',
                        p_to_month   IN DATE DEFAULT NULL) IS
    l_user      app_user%ROWTYPE;
    l_basket_id NUMBER;
    l_min       NUMBER;
    l_from      DATE := TRUNC(p_from_month, 'MM');
    l_to        DATE := ADD_MONTHS(TRUNC(NVL(p_to_month, SYSDATE), 'MM'), 1);   -- exclusive

    CURSOR c_cost (p_b NUMBER, p_from DATE, p_to DATE, p_min NUMBER) IS
      SELECT market_id, month_start, basket_cost, items_priced, prev_cost,
             CASE WHEN prev_cost > 0 THEN ROUND((basket_cost - prev_cost) / prev_cost * 100, 2) END AS change_pct
      FROM (
        SELECT x.market_id, x.m AS month_start, ROUND(x.cost, 2) AS basket_cost, x.items_priced,
               CASE WHEN LAG(x.m) OVER (PARTITION BY x.market_id ORDER BY x.m) = ADD_MONTHS(x.m, -1)
                    THEN LAG(ROUND(x.cost, 2)) OVER (PARTITION BY x.market_id ORDER BY x.m)
               END AS prev_cost
        FROM (
          WITH mp AS (
            SELECT p.market_id, TRUNC(p.price_date, 'MM') AS m, p.commodity_id,
                   AVG(p.norm_price_rwf) AS price
            FROM   price_record p
            JOIN   unit_of_measure u ON u.unit_id = p.unit_id AND u.usable_in_basket = 'Y'
            WHERE  p.price_type = 'Retail' AND p.review_status = 'VALID'
            AND    p.commodity_id IN (SELECT commodity_id FROM basket_item WHERE basket_id = p_b)
            AND    p.price_date >= ADD_MONTHS(p_from, -1) AND p.price_date < p_to
            GROUP  BY p.market_id, TRUNC(p.price_date, 'MM'), p.commodity_id),
          nat AS (
            SELECT m, commodity_id, MEDIAN(price) AS price FROM mp GROUP BY m, commodity_id),
          mk AS (SELECT DISTINCT market_id, m FROM mp),
          grid AS (
            SELECT mk.market_id, mk.m, bi.commodity_id, bi.qty_per_month
            FROM   mk CROSS JOIN basket_item bi WHERE bi.basket_id = p_b)
          SELECT g.market_id, g.m,
                 SUM(g.qty_per_month * NVL(mp.price, nat.price)) AS cost,
                 COUNT(mp.price) AS items_priced
          FROM   grid g
          LEFT   JOIN mp  ON mp.market_id = g.market_id AND mp.m = g.m AND mp.commodity_id = g.commodity_id
          LEFT   JOIN nat ON nat.m = g.m AND nat.commodity_id = g.commodity_id
          GROUP  BY g.market_id, g.m
          HAVING COUNT(mp.price) >= p_min
        ) x
      )
      WHERE month_start >= p_from;

    TYPE t_rows IS TABLE OF c_cost%ROWTYPE;
    l_rows  t_rows;
    l_total NUMBER := 0;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ANALYST,ADMIN', 'calculate basket costs');

    BEGIN
      SELECT basket_id INTO l_basket_id FROM (
        SELECT basket_id FROM basket WHERE is_active = 'Y' ORDER BY basket_id DESC)
      WHERE ROWNUM = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'There is no active basket.');
    END;
    SELECT setting_value INTO l_min FROM system_setting WHERE setting_key = 'MIN_BASKET_ITEMS';

    -- recalculate the chosen period from scratch
    DELETE FROM basket_cost_monthly
    WHERE  basket_id = l_basket_id AND month_start >= l_from AND month_start < l_to;

    OPEN c_cost(l_basket_id, l_from, l_to, l_min);
    LOOP
      FETCH c_cost BULK COLLECT INTO l_rows LIMIT 2000;
      EXIT WHEN l_rows.COUNT = 0;
      FORALL i IN 1 .. l_rows.COUNT
        INSERT INTO basket_cost_monthly
          (market_id, basket_id, month_start, basket_cost, items_priced, prev_cost, change_pct)
        VALUES
          (l_rows(i).market_id, l_basket_id, l_rows(i).month_start, l_rows(i).basket_cost,
           l_rows(i).items_priced, l_rows(i).prev_cost, l_rows(i).change_pct);
      l_total := l_total + l_rows.COUNT;
    END LOOP;
    CLOSE c_cost;

    pkg_security.log_action('BASKET_COST_MONTHLY', TO_CHAR(l_basket_id), 'DECISION', NULL,
      'recalculated ' || l_total || ' market-months from ' || TO_CHAR(l_from, 'YYYY-MM'));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Basket cost calculated: ' || l_total || ' market-months from ' ||
                         TO_CHAR(l_from, 'YYYY-MM') || ' (basket id ' || l_basket_id || ').');
  END calc_costs;

  -- Sets the three bands in one step so they stay contiguous:
  -- AFFORDABLE below p_strained_from, STRAINED up to p_unaffordable_from, UNAFFORDABLE above.
  PROCEDURE set_thresholds (p_actor IN VARCHAR2, p_strained_from IN NUMBER, p_unaffordable_from IN NUMBER) IS
    l_user app_user%ROWTYPE;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ADMIN', 'change affordability thresholds');
    IF p_strained_from IS NULL OR p_unaffordable_from IS NULL
       OR p_strained_from <= 0 OR p_unaffordable_from <= p_strained_from OR p_unaffordable_from >= 999 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value,
        'Thresholds must satisfy 0 < strained_from < unaffordable_from < 999.');
    END IF;
    UPDATE affordability_level SET min_pct = 0,                  max_pct = p_strained_from     WHERE level_code = 'AFFORDABLE';
    UPDATE affordability_level SET min_pct = p_strained_from,    max_pct = p_unaffordable_from WHERE level_code = 'STRAINED';
    UPDATE affordability_level SET min_pct = p_unaffordable_from, max_pct = 999                WHERE level_code = 'UNAFFORDABLE';
    pkg_security.log_action('AFFORDABILITY_LEVEL', 'ALL', 'UPDATE', NULL,
      'strained from ' || p_strained_from || '%, unaffordable from ' || p_unaffordable_from || '%');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Thresholds set. Re-run pkg_basket.calc_costs to apply them to existing rows.');
  END set_thresholds;

END pkg_basket;
/

-- ---------- 7. A view the website and the AI feature can read ----------
CREATE OR REPLACE VIEW v_affordability AS
SELECT b.month_start, r.region_name, d.district_name, m.market_name, b.market_id,
       b.basket_cost, b.items_priced, b.prev_cost, b.change_pct,
       b.income_rwf, b.afford_pct, b.level_code
FROM   basket_cost_monthly b
JOIN   market   m ON m.market_id = b.market_id
JOIN   district d ON d.district_id = m.district_id
JOIN   region   r ON r.region_id = d.region_id;

SHOW ERRORS

-- ===========================================================
-- RUN THESE AFTER THE FILE COMPILES (one at a time, F5 or F9):
--
 SET SERVEROUTPUT ON
BEGIN pkg_basket.calc_costs('analyst1'); 
END; 
/
SELECT COUNT(*), MIN(month_start), MAX(month_start) FROM basket_cost_monthly;
SELECT region_name, ROUND(AVG(basket_cost)) cost, ROUND(AVG(afford_pct),1) pct, COUNT(*) n
FROM v_affordability GROUP BY region_name ORDER BY pct;
  SELECT MIN(afford_pct), ROUND(PERCENTILE_CONT(0.33) WITHIN GROUP (ORDER BY afford_pct),1) p33,
         ROUND(PERCENTILE_CONT(0.66) WITHIN GROUP (ORDER BY afford_pct),1) p66, MAX(afford_pct)
  FROM basket_cost_monthly;
  SELECT alert_type, COUNT(*) FROM app_alert GROUP BY alert_type;
-- ===========================================================

SELECT 'ALL' AS grp, COUNT(*) AS n,
       ROUND(MIN(afford_pct),1) AS min_pct,
       ROUND(PERCENTILE_CONT(0.33) WITHIN GROUP (ORDER BY afford_pct),1) AS p33,
       ROUND(PERCENTILE_CONT(0.66) WITHIN GROUP (ORDER BY afford_pct),1) AS p66,
       ROUND(MAX(afford_pct),1) AS max_pct,
       ROUND(AVG(basket_cost)) AS avg_cost
FROM   v_affordability
UNION ALL
SELECT region_name, COUNT(*), ROUND(MIN(afford_pct),1),
       ROUND(PERCENTILE_CONT(0.33) WITHIN GROUP (ORDER BY afford_pct),1),
       ROUND(PERCENTILE_CONT(0.66) WITHIN GROUP (ORDER BY afford_pct),1),
       ROUND(MAX(afford_pct),1), ROUND(AVG(basket_cost))
FROM   v_affordability GROUP BY region_name;

SET SERVEROUTPUT ON
BEGIN pkg_basket.set_thresholds('admin', 18, 22); END;
/
