-- 19_automatic_actions.sql
-- Step 9.0: two more automatic actions, so the system has 5 besides the history (requirement 5):
--   1. trg_trade_read_only    (11)  blocks any change to trade rows               - rule 1
--   2. trg_world_read_only    (11)  blocks any change to World totals             - rule 1
--   3. trg_threshold_alerts   (11)  creates the alerts when a threshold is saved
--   4. trg_watchlist_fill     (new) fills each new watchlist row with that product's 2026 prediction
--                                   and warning, taken from PREDICTIONS at that moment
--   5. trg_priority_status    (new) when a product is marked (or unmarked) as a priority, updates the
--                                   status of all its alerts to PRIORITY (or back to NEW)
--      trg_alert_status_fill  (new) part of action 5: a new alert for a product that is already a
--                                   priority gets the status PRIORITY straight away
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
--
-- Kept on purpose as demo data: maker1 watches sugar (1701), which has a 2026 warning.

------------------------------------------------------------------------------
-- 0. New columns
------------------------------------------------------------------------------
ALTER TABLE watchlist ADD (
  predicted_2026_usd NUMBER(18,3),
  change_pct         NUMBER(14,1),
  warning_when_added CHAR(1) CONSTRAINT ck_wl_warning CHECK (warning_when_added IN ('Y', 'N'))
);

ALTER TABLE alerts ADD (
  status VARCHAR2(10) DEFAULT 'NEW'
         CONSTRAINT nn_alerts_status NOT NULL
         CONSTRAINT ck_alerts_status CHECK (status IN ('NEW', 'PRIORITY'))
);

------------------------------------------------------------------------------
-- 4. Fill the 2026 prediction and warning into each new watchlist row
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_watchlist_fill
  BEFORE INSERT ON watchlist
  FOR EACH ROW
BEGIN
  SELECT predicted_usd, change_pct, warning
  INTO   :NEW.predicted_2026_usd, :NEW.change_pct, :NEW.warning_when_added
  FROM   predictions
  WHERE  hs_code     = :NEW.hs_code
  AND    target_year = predict_pkg.c_target_year
  AND    is_best     = 'Y';
EXCEPTION
  WHEN NO_DATA_FOUND THEN       -- no prediction for this product (too few years of imports)
    :NEW.predicted_2026_usd := NULL;
    :NEW.change_pct         := NULL;
    :NEW.warning_when_added := NULL;
END;
/

------------------------------------------------------------------------------
-- 5. A priority changes the status of the product's alerts
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_priority_status
  AFTER INSERT OR DELETE ON priority_products
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    UPDATE alerts SET status = 'PRIORITY' WHERE hs_code = :NEW.hs_code;
  ELSE
    UPDATE alerts SET status = 'NEW' WHERE hs_code = :OLD.hs_code;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_alert_status_fill
  BEFORE INSERT ON alerts
  FOR EACH ROW
DECLARE
  l_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_count FROM priority_products WHERE hs_code = :NEW.hs_code;
  :NEW.status := CASE WHEN l_count > 0 THEN 'PRIORITY' ELSE 'NEW' END;
END;
/

------------------------------------------------------------------------------
-- Rows that existed before these triggers get the same values once
------------------------------------------------------------------------------
UPDATE watchlist w
SET   (predicted_2026_usd, change_pct, warning_when_added) =
      (SELECT p.predicted_usd, p.change_pct, p.warning FROM predictions p
       WHERE  p.hs_code = w.hs_code AND p.target_year = 2026 AND p.is_best = 'Y');

UPDATE alerts SET status = 'PRIORITY' WHERE hs_code IN (SELECT hs_code FROM priority_products);
COMMIT;

------------------------------------------------------------------------------
-- The website views show the new columns (grants to CHATBOT_APP are kept)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_alerts AS
SELECT a.alert_id,
       a.threshold_id,
       u.username      AS set_by,
       t.growth_pct    AS threshold_pct,
       t.start_year,
       t.end_year,
       a.hs_code,
       n.product_name,
       a.alert_type,
       a.start_value_usd,
       a.end_value_usd,
       a.growth_pct,
       a.status,
       CASE WHEN a.status = 'PRIORITY' THEN 'Y' ELSE 'N' END AS is_priority,
       a.created_at
FROM   alerts a
JOIN   alert_thresholds t ON t.threshold_id = a.threshold_id
JOIN   app_users u        ON u.user_id      = t.user_id
JOIN   v_product_names n  ON n.hs_code      = a.hs_code;

CREATE OR REPLACE VIEW v_watchlists AS
SELECT u.username,
       u.full_name,
       w.hs_code,
       n.product_name,
       w.added_at,
       w.warning_when_added,
       p.last_actual_usd AS imports_2025_usd,
       p.predicted_usd   AS predicted_2026_usd,
       p.change_pct,
       p.warning,
       p.best_method
FROM   watchlist w
JOIN   app_users u            ON u.user_id = w.user_id
JOIN   v_product_names n      ON n.hs_code = w.hs_code
LEFT JOIN v_import_predictions p ON p.hs_code = w.hs_code;

------------------------------------------------------------------------------
-- Tests: each trigger reacts to a real action done through ACTIONS_PKG
------------------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  l_hs         VARCHAR2(4);
  l_pred       NUMBER;
  l_warn       CHAR(1);
  l_total      NUMBER;
  l_priority   NUMBER;
  l_new_id     NUMBER;
  l_expected   NUMBER;
BEGIN
  DBMS_OUTPUT.PUT_LINE('============= AUTOMATIC ACTIONS 4 AND 5 =============');

  -- Action 4: maker1 adds sugar (1701) to the watchlist; the row is filled automatically
  actions_pkg.add_to_watchlist('maker1', '1701');
  SELECT w.predicted_2026_usd, w.warning_when_added INTO l_pred, l_warn
  FROM   watchlist w JOIN app_users u ON u.user_id = w.user_id
  WHERE  u.username = 'maker1' AND w.hs_code = '1701';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_pred IS NOT NULL THEN 'PASS' ELSE 'FAIL' END ||
    '  A4 trg_watchlist_fill: sugar row filled with 2026 prediction $' ||
    TO_CHAR(ROUND(l_pred / 1e6, 1), 'FM999,990.0') || 'M, warning ' || l_warn);

  -- Action 5: policy1 marks the alert product with the largest growth as a priority
  SELECT hs_code INTO l_hs
  FROM  (SELECT hs_code FROM alerts WHERE status = 'NEW' AND alert_type = 'GROWTH'
         ORDER BY end_value_usd - start_value_usd DESC)
  WHERE ROWNUM = 1;

  actions_pkg.mark_priority('policy1', l_hs, 'Test of the automatic status update.');
  SELECT COUNT(*), SUM(CASE WHEN status = 'PRIORITY' THEN 1 ELSE 0 END)
  INTO   l_total, l_priority FROM alerts WHERE hs_code = l_hs;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_total = l_priority THEN 'PASS' ELSE 'FAIL' END ||
    '  A5 trg_priority_status: product ' || l_hs || ' marked, ' || l_priority || ' of ' || l_total ||
    ' alerts now PRIORITY');

  actions_pkg.remove_priority('policy1', l_hs);
  SELECT SUM(CASE WHEN status = 'NEW' THEN 1 ELSE 0 END) INTO l_priority FROM alerts WHERE hs_code = l_hs;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_total = l_priority THEN 'PASS' ELSE 'FAIL' END ||
    '  A5 trg_priority_status: priority removed, ' || l_priority || ' of ' || l_total || ' alerts back to NEW');

  -- Action 5 (fill part): a new threshold; its alerts for priority products start as PRIORITY
  actions_pkg.set_threshold('policy1', 10, 2021, 2025, l_new_id);
  SELECT COUNT(*) INTO l_expected FROM alerts
  WHERE  threshold_id = l_new_id AND hs_code IN (SELECT hs_code FROM priority_products);
  SELECT COUNT(*) INTO l_priority FROM alerts WHERE threshold_id = l_new_id AND status = 'PRIORITY';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_expected = l_priority THEN 'PASS' ELSE 'FAIL' END ||
    '  A5 trg_alert_status_fill: new threshold ' || l_new_id || ', ' || l_priority ||
    ' alert(s) for priority products started as PRIORITY (expected ' || l_expected || ')');
  actions_pkg.remove_threshold('policy1', l_new_id);
  DBMS_OUTPUT.PUT_LINE('      (test threshold ' || l_new_id || ' removed again)');
END;
/

PROMPT ===== All triggers =====
SELECT trigger_name, table_name, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;
