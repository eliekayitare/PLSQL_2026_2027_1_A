-- ===========================================================
-- 07_triggers.sql   
-- Automatic actions, each reacting to a real event:
--   T1  trg_price_fill_norm        FILLS a calculated value (price per base unit)
--   T2  trg_price_block_edit       BLOCKS a direct edit of a price (must use a correction)
--   T3  trg_price_outlier_alert    CREATES an alert when an outlier price is entered
--   H1  trg_price_audit            HISTORY: who changed what and when
-- (T4 cost-jump alert and T5 affordability level come with the basket cost step.)
-- ===========================================================

-- T1: price per kg or litre is filled automatically when a price is inserted or changed
CREATE OR REPLACE TRIGGER trg_price_fill_norm
BEFORE INSERT OR UPDATE OF price_rwf, unit_id ON price_record
FOR EACH ROW
DECLARE
  l_factor NUMBER;
BEGIN
  -- bulk-loaded rows arrive with the value already filled
  IF UPDATING OR :NEW.norm_price_rwf IS NULL THEN
    SELECT to_base_factor INTO l_factor FROM unit_of_measure WHERE unit_id = :NEW.unit_id;
    :NEW.norm_price_rwf := :NEW.price_rwf * l_factor;
  END IF;
END trg_price_fill_norm;
/

-- T2: nobody can change a stored price directly, in the website or in SQL Developer.
-- Only pkg_price.decide_correction (an approved correction) sets the internal flag.
CREATE OR REPLACE TRIGGER trg_price_block_edit
BEFORE UPDATE OF price_rwf ON price_record
FOR EACH ROW
WHEN (NEW.price_rwf <> OLD.price_rwf)
BEGIN
  IF NOT pkg_price.g_internal_update THEN
    RAISE_APPLICATION_ERROR(pkg_errors.c_direct_change,
      'Prices cannot be edited directly. Request a correction with a reason; an Analyst or Admin must approve it.');
  END IF;
END trg_price_block_edit;
/

-- T3: an outlier entered by an officer creates an alert for the Analyst.
-- (Rows from the bulk load have entered_by NULL, so they do not create 1,691 alerts.)
CREATE OR REPLACE TRIGGER trg_price_outlier_alert
AFTER INSERT ON price_record
FOR EACH ROW
WHEN (NEW.review_status = 'PENDING_REVIEW' AND NEW.entered_by IS NOT NULL)
DECLARE
  l_name VARCHAR2(100);
BEGIN
  SELECT commodity_name INTO l_name FROM commodity WHERE commodity_id = :NEW.commodity_id;
  INSERT INTO app_alert (market_id, month_start, alert_type, message)
  VALUES (:NEW.market_id, TRUNC(:NEW.price_date, 'MM'), 'OUTLIER',
          'Price ' || :NEW.price_id || ' for ' || l_name || ' (' || :NEW.price_rwf ||
          ' RWF) looks unusual and needs Analyst review.');
END trg_price_outlier_alert;
/

-- H1: history of price changes. Bulk-loaded inserts are skipped (load_run records those);
-- manual inserts and every update are recorded with the app user who did it.
CREATE OR REPLACE TRIGGER trg_price_audit
AFTER INSERT OR UPDATE OF price_rwf, review_status ON price_record
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    IF :NEW.entered_by IS NOT NULL THEN
      pkg_security.log_action('PRICE_RECORD', TO_CHAR(:NEW.price_id), 'INSERT', NULL,
        'price=' || :NEW.price_rwf || '; status=' || :NEW.review_status ||
        '; market=' || :NEW.market_id || '; commodity=' || :NEW.commodity_id);
    END IF;
  ELSE
    IF :NEW.price_rwf <> :OLD.price_rwf OR :NEW.review_status <> :OLD.review_status THEN
      pkg_security.log_action('PRICE_RECORD', TO_CHAR(:NEW.price_id), 'UPDATE',
        'price=' || :OLD.price_rwf || '; status=' || :OLD.review_status,
        'price=' || :NEW.price_rwf || '; status=' || :NEW.review_status);
    END IF;
  END IF;
END trg_price_audit;
/

SHOW ERRORS

-- ===========================================================
-- Quick checks (run after the triggers compile, with Dbms Output open)
-- ===========================================================
SET SERVEROUTPUT ON
DECLARE
  l_id NUMBER; l_status VARCHAR2(15); l_norm NUMBER;
BEGIN
  -- T1: the normalised price is filled on insert
  pkg_price.enter_price('officer1', 1076, 50, 'KG', DATE '2026-10-20', 650, 'Retail', l_id, l_status);
  SELECT norm_price_rwf INTO l_norm FROM price_record WHERE price_id = l_id;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_norm = 650 THEN 'PASS' ELSE 'FAIL' END || '  T1 norm price filled = ' || l_norm);

  -- T2: a direct update is blocked
  BEGIN
    UPDATE price_record SET price_rwf = 1 WHERE price_id = l_id;
    DBMS_OUTPUT.PUT_LINE('FAIL  T2 direct update was allowed');
    ROLLBACK;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = -20218 THEN 'PASS' ELSE 'FAIL' END || '  T2 ' || SUBSTR(SQLERRM, 12, 90));
  END;

  -- T3: an outlier creates an alert
  pkg_price.enter_price('officer1', 1076, 50, 'KG', DATE '2026-10-21', 95000, 'Retail', l_id, l_status);
  DBMS_OUTPUT.PUT_LINE('INFO  outlier saved with status ' || l_status || ' (price id ' || l_id || ')');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('INFO  ' || SQLERRM || '  (a duplicate error means this check was run before)');
END;
/
SELECT alert_id, alert_type, status, SUBSTR(message, 1, 80) AS message FROM app_alert ORDER BY alert_id DESC FETCH FIRST 3 ROWS ONLY;
SELECT audit_id, table_name, action_type, done_by, SUBSTR(new_value, 1, 60) AS new_value
FROM   audit_log ORDER BY audit_id DESC FETCH FIRST 5 ROWS ONLY;
