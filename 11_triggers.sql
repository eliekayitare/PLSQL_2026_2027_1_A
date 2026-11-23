-- 11_triggers.sql
-- Step 5.1: 7 triggers that react to real events, and the change history.
--   1-2  Rule 1: trade data and World totals are read-only after loading
--   3    A new threshold automatically creates its alerts
--   4-7  History: who did what, and when, for thresholds, priorities, watchlists and accounts
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

------------------------------------------------------------------------------
-- 0. Alerts need a type: GROWTH (grew more than the threshold) or NEW_IMPORT
--    (no imports in the start year, some in the end year, so no % can be calculated)
------------------------------------------------------------------------------
ALTER TABLE alerts ADD (alert_type VARCHAR2(20) DEFAULT 'GROWTH'
                        CONSTRAINT nn_alerts_type NOT NULL
                        CONSTRAINT ck_alerts_type CHECK (alert_type IN ('GROWTH', 'NEW_IMPORT')));

------------------------------------------------------------------------------
-- 1. Rule 1: nobody can change or delete trade rows
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_trade_read_only
  BEFORE UPDATE OR DELETE ON trade_records
BEGIN
  RAISE_APPLICATION_ERROR(-20060,
    'Trade data is read-only (rule 1): rows in TRADE_RECORDS cannot be changed or deleted. ' ||
    'The answers must always reflect the official UN Comtrade data.');
END;
/

------------------------------------------------------------------------------
-- 2. Rule 1: nobody can change or delete World totals
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_world_read_only
  BEFORE UPDATE OR DELETE ON world_totals
BEGIN
  RAISE_APPLICATION_ERROR(-20061,
    'World totals are read-only (rule 1): rows in WORLD_TOTALS cannot be changed or deleted.');
END;
/

------------------------------------------------------------------------------
-- 3. When a policymaker saves a threshold, create its alerts automatically.
--    A product is flagged when:
--      - Rwanda exported it (flow X only, never re-exports: rule 3) in any year 2014-2025, and
--      - its total imports grew by more than the threshold % from the start year to the end year
--        (GROWTH), or it had no imports in the start year but some in the end year (NEW_IMPORT).
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_threshold_alerts
  AFTER INSERT ON alert_thresholds
  FOR EACH ROW
BEGIN
  INSERT INTO alerts (threshold_id, hs_code, start_value_usd, end_value_usd, growth_pct, alert_type)
  SELECT :NEW.threshold_id,
         imp.hs_code,
         imp.start_value,
         imp.end_value,
         CASE WHEN imp.start_value > 0
              THEN ROUND((imp.end_value - imp.start_value) / imp.start_value * 100, 1)
         END,
         CASE WHEN imp.start_value > 0 THEN 'GROWTH' ELSE 'NEW_IMPORT' END
  FROM  (SELECT hs_code,
                SUM(CASE WHEN period_year = :NEW.start_year THEN trade_value_usd ELSE 0 END) AS start_value,
                SUM(CASE WHEN period_year = :NEW.end_year   THEN trade_value_usd ELSE 0 END) AS end_value
         FROM   trade_records
         WHERE  flow_code = 'M'
         AND    period_year IN (:NEW.start_year, :NEW.end_year)
         GROUP  BY hs_code) imp
  WHERE  imp.hs_code IN (SELECT hs_code FROM trade_records WHERE flow_code = 'X')
  AND  ( (imp.start_value > 0
          AND (imp.end_value - imp.start_value) / imp.start_value * 100 > :NEW.growth_pct)
      OR (imp.start_value = 0 AND imp.end_value > 0) );
END;
/

------------------------------------------------------------------------------
-- 4. History: thresholds added or removed
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_hist_thresholds
  AFTER INSERT OR DELETE ON alert_thresholds
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (access_pkg.current_user_id, 'ALERT_THRESHOLDS', 'INSERT',
            'threshold_id=' || :NEW.threshold_id,
            'Imports growth over ' || :NEW.growth_pct || '% from ' || :NEW.start_year ||
            ' to ' || :NEW.end_year);
  ELSIF DELETING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, old_value)
    VALUES (access_pkg.current_user_id, 'ALERT_THRESHOLDS', 'DELETE',
            'threshold_id=' || :OLD.threshold_id,
            'Imports growth over ' || :OLD.growth_pct || '% from ' || :OLD.start_year ||
            ' to ' || :OLD.end_year);
  END IF;
END;
/

------------------------------------------------------------------------------
-- 5. History: priorities marked or removed
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_hist_priorities
  AFTER INSERT OR DELETE ON priority_products
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (access_pkg.current_user_id, 'PRIORITY_PRODUCTS', 'INSERT',
            'hs_code=' || :NEW.hs_code, SUBSTR('Note: ' || :NEW.decision_note, 1, 4000));
  ELSIF DELETING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, old_value)
    VALUES (access_pkg.current_user_id, 'PRIORITY_PRODUCTS', 'DELETE',
            'hs_code=' || :OLD.hs_code, SUBSTR('Note: ' || :OLD.decision_note, 1, 4000));
  END IF;
END;
/

------------------------------------------------------------------------------
-- 6. History: watchlist products added or removed
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_hist_watchlist
  AFTER INSERT OR DELETE ON watchlist
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (access_pkg.current_user_id, 'WATCHLIST', 'INSERT',
            'user_id=' || :NEW.user_id || ', hs_code=' || :NEW.hs_code, 'Added to watchlist');
  ELSIF DELETING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, old_value)
    VALUES (access_pkg.current_user_id, 'WATCHLIST', 'DELETE',
            'user_id=' || :OLD.user_id || ', hs_code=' || :OLD.hs_code, 'Removed from watchlist');
  END IF;
END;
/

------------------------------------------------------------------------------
-- 7. History: accounts created, activated or deactivated
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_hist_users
  AFTER INSERT OR UPDATE ON app_users
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (access_pkg.current_user_id, 'APP_USERS', 'INSERT',
            'username=' || :NEW.username,
            'Created with role_id ' || :NEW.role_id || ', active ' || :NEW.is_active);
  ELSIF UPDATING AND :OLD.is_active <> :NEW.is_active THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, old_value, new_value)
    VALUES (access_pkg.current_user_id, 'APP_USERS', 'UPDATE',
            'username=' || :NEW.username,
            'active ' || :OLD.is_active, 'active ' || :NEW.is_active);
  END IF;
END;
/

------------------------------------------------------------------------------
-- Check: all 7 triggers exist and are enabled
------------------------------------------------------------------------------
SELECT trigger_name, table_name, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;
