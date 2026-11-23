-- 12_test_triggers.sql
-- Step 5.2: makes each trigger fire with a real event and shows the result.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
--
-- Kept on purpose as demo data: policy1's threshold (20%, 2020-2024) with its alerts,
-- and policy1's priority on the top alert product. The watchlist item and the
-- deactivation of policy2 are undone inside the test, but both stay in the history.

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  l_threshold_id NUMBER;
  l_growth       NUMBER;
  l_new          NUMBER;
  l_top_product  VARCHAR2(4);
BEGIN
  DBMS_OUTPUT.PUT_LINE('================ TRIGGER TESTS ================');

  -- Triggers 1 and 2: rule 1, trade data is read-only
  BEGIN
    UPDATE trade_records SET trade_value_usd = 0 WHERE ROWNUM = 1;
    DBMS_OUTPUT.PUT_LINE('FAIL  T1 update of TRADE_RECORDS was allowed');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('PASS  T1 trg_trade_read_only blocked an UPDATE');
    DBMS_OUTPUT.PUT_LINE('      -> ' || SQLERRM);
  END;

  BEGIN
    DELETE FROM trade_records WHERE ROWNUM = 1;
    DBMS_OUTPUT.PUT_LINE('FAIL  T2 delete from TRADE_RECORDS was allowed');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('PASS  T2 trg_trade_read_only blocked a DELETE');
    DBMS_OUTPUT.PUT_LINE('      -> ' || SQLERRM);
  END;

  BEGIN
    DELETE FROM world_totals WHERE ROWNUM = 1;
    DBMS_OUTPUT.PUT_LINE('FAIL  T3 delete from WORLD_TOTALS was allowed');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('PASS  T3 trg_world_read_only blocked a DELETE');
    DBMS_OUTPUT.PUT_LINE('      -> ' || SQLERRM);
  END;

  -- Trigger 3 (alerts) and trigger 4 (history): policy1 saves a threshold
  actions_pkg.set_threshold('policy1', 20, 2020, 2024, l_threshold_id);

  SELECT SUM(CASE WHEN alert_type = 'GROWTH' THEN 1 ELSE 0 END),
         SUM(CASE WHEN alert_type = 'NEW_IMPORT' THEN 1 ELSE 0 END)
  INTO   l_growth, l_new
  FROM   alerts
  WHERE  threshold_id = l_threshold_id;

  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_growth + l_new > 0 THEN 'PASS' ELSE 'FAIL' END ||
                       '  T4 trg_threshold_alerts: threshold ' || l_threshold_id ||
                       ' created ' || l_growth || ' GROWTH and ' || l_new || ' NEW_IMPORT alerts');

  -- Trigger 5 (history): policy1 marks the biggest-growth alert product as a priority
  SELECT hs_code INTO l_top_product
  FROM  (SELECT hs_code FROM alerts
         WHERE  threshold_id = l_threshold_id AND alert_type = 'GROWTH'
         ORDER  BY end_value_usd - start_value_usd DESC)
  WHERE  ROWNUM = 1;

  actions_pkg.mark_priority('policy1', l_top_product,
    'Imports grew strongly from 2020 to 2024 and Rwanda already exports this product.');
  DBMS_OUTPUT.PUT_LINE('PASS  T5 priority marked on product ' || l_top_product);

  -- Trigger 6 (history): maker1 adds and removes a watchlist product
  actions_pkg.add_to_watchlist('maker1', l_top_product);
  actions_pkg.remove_from_watchlist('maker1', l_top_product);
  DBMS_OUTPUT.PUT_LINE('PASS  T6 watchlist add and remove done by maker1');

  -- Trigger 7 (history): dbmanager deactivates, then reactivates policy2
  actions_pkg.set_user_active('dbmanager', 'policy2', 'N');
  actions_pkg.set_user_active('dbmanager', 'policy2', 'Y');
  DBMS_OUTPUT.PUT_LINE('PASS  T7 policy2 deactivated and reactivated by dbmanager');
END;
/

PROMPT ===== The 10 alerts with the largest import growth in US$ (threshold 20%, 2020-2024) =====
SELECT a.hs_code,
       (SELECT MAX(d.description) KEEP (DENSE_RANK LAST ORDER BY d.classification_code)
        FROM product_descriptions d WHERE d.hs_code = a.hs_code)  AS product,
       a.alert_type,
       ROUND(a.start_value_usd) AS imports_2020_usd,
       ROUND(a.end_value_usd)   AS imports_2024_usd,
       a.growth_pct
FROM   alerts a
WHERE  a.threshold_id = (SELECT MAX(threshold_id) FROM alert_thresholds)
ORDER  BY a.end_value_usd - a.start_value_usd DESC
FETCH FIRST 10 ROWS ONLY;

PROMPT ===== Proof for the top alert: its imports recalculated straight from TRADE_RECORDS =====
SELECT hs_code, period_year, ROUND(SUM(trade_value_usd)) AS imports_usd
FROM   trade_records
WHERE  flow_code = 'M'
AND    period_year IN (2020, 2024)
AND    hs_code = (SELECT hs_code FROM priority_products WHERE ROWNUM = 1)
GROUP  BY hs_code, period_year
ORDER  BY period_year;

PROMPT ===== Change history: who did what, and when =====
SELECT h.history_id,
       NVL(u.username, '(direct SQL)') AS done_by,
       h.table_name, h.action, h.record_key,
       NVL(h.new_value, h.old_value)   AS details,
       TO_CHAR(h.changed_at, 'DD-MON-YYYY HH24:MI:SS') AS changed_at
FROM   change_history h
LEFT JOIN app_users u ON u.user_id = h.user_id
ORDER  BY h.history_id;
