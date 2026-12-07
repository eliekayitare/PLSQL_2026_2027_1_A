-- ===========================================================
-- 09_fixes.sql  
-- Improvements after reviewing the instructor's demo video:
--   A. Name every primary key (pk_...) so you can explain it in the demo
--   B. Setting for the extreme-outlier rejection used by the load package
--   C. pkg_alert: close an alert (a recorded decision)
--   D. pkg_catalog: only the Admin changes basket items and income references (rule R8)
-- ===========================================================

-- ---------- A. Name primary keys ----------
BEGIN
  FOR r IN (SELECT table_name, constraint_name
            FROM   user_constraints
            WHERE  constraint_type = 'P' AND constraint_name LIKE 'SYS\_C%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'ALTER TABLE ' || r.table_name ||
                      ' RENAME CONSTRAINT ' || r.constraint_name ||
                      ' TO PK_' || SUBSTR(r.table_name, 1, 27);
  END LOOP;
END;
/

-- ---------- B. Setting ----------
INSERT INTO system_setting (setting_key, setting_value, description)
SELECT 'EXTREME_OUTLIER_FACTOR', 10,
       'Price above factor x median, or below median / factor, is rejected as a data error'
FROM dual WHERE NOT EXISTS (SELECT 1 FROM system_setting WHERE setting_key = 'EXTREME_OUTLIER_FACTOR');
COMMIT;

-- ---------- C. Close alerts ----------
CREATE OR REPLACE PACKAGE pkg_alert AS
  PROCEDURE close_alert (p_actor IN VARCHAR2, p_alert_id IN NUMBER, p_note IN VARCHAR2);
END pkg_alert;
/

CREATE OR REPLACE PACKAGE BODY pkg_alert AS
  PROCEDURE close_alert (p_actor IN VARCHAR2, p_alert_id IN NUMBER, p_note IN VARCHAR2) IS
    l_user   app_user%ROWTYPE;
    l_status VARCHAR2(15);
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ANALYST,ADMIN', 'close alerts');
    IF p_note IS NULL OR LENGTH(TRIM(p_note)) < 5 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_reason_required, 'A written note (5+ characters) is required to close an alert.');
    END IF;
    BEGIN
      SELECT status INTO l_status FROM app_alert WHERE alert_id = p_alert_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Alert ' || p_alert_id || ' does not exist.');
    END;
    IF l_status <> 'OPEN' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state, 'Alert ' || p_alert_id || ' is already closed.');
    END IF;
    UPDATE app_alert SET status = 'CLOSED', closed_by = l_user.user_id WHERE alert_id = p_alert_id;
    pkg_security.log_action('APP_ALERT', TO_CHAR(p_alert_id), 'DECISION',
                            'status=OPEN', 'status=CLOSED; note=' || p_note);
    COMMIT;
  END close_alert;
END pkg_alert;
/

-- ---------- D. Admin-only catalog changes (rule R8) ----------
CREATE OR REPLACE PACKAGE pkg_catalog AS
  PROCEDURE set_basket_item (p_actor IN VARCHAR2, p_basket_id IN NUMBER,
                             p_commodity_id IN NUMBER, p_qty_per_month IN NUMBER);
  PROCEDURE remove_basket_item (p_actor IN VARCHAR2, p_basket_id IN NUMBER, p_commodity_id IN NUMBER);
  PROCEDURE set_income (p_actor IN VARCHAR2, p_region_id IN NUMBER, p_ref_year IN NUMBER,
                        p_monthly_income IN NUMBER, p_source_name IN VARCHAR2, p_source_url IN VARCHAR2);
END pkg_catalog;
/

CREATE OR REPLACE PACKAGE BODY pkg_catalog AS

  PROCEDURE set_basket_item (p_actor IN VARCHAR2, p_basket_id IN NUMBER,
                             p_commodity_id IN NUMBER, p_qty_per_month IN NUMBER) IS
    l_user app_user%ROWTYPE;
    l_old  NUMBER;
    l_n    NUMBER;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ADMIN', 'change basket items');
    IF p_qty_per_month IS NULL OR p_qty_per_month <= 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Quantity per month must be greater than 0.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM basket WHERE basket_id = p_basket_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Basket ' || p_basket_id || ' does not exist.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM commodity WHERE commodity_id = p_commodity_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Commodity ' || p_commodity_id || ' does not exist.');
    END IF;
    BEGIN
      SELECT qty_per_month INTO l_old FROM basket_item
      WHERE basket_id = p_basket_id AND commodity_id = p_commodity_id;
      UPDATE basket_item SET qty_per_month = p_qty_per_month
      WHERE basket_id = p_basket_id AND commodity_id = p_commodity_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_old := NULL;
        INSERT INTO basket_item (basket_id, commodity_id, qty_per_month)
        VALUES (p_basket_id, p_commodity_id, p_qty_per_month);
    END;
    pkg_security.log_action('BASKET_ITEM', p_basket_id || '/' || p_commodity_id,
                            CASE WHEN l_old IS NULL THEN 'INSERT' ELSE 'UPDATE' END,
                            CASE WHEN l_old IS NULL THEN NULL ELSE 'qty=' || l_old END,
                            'qty=' || p_qty_per_month);
    COMMIT;
  END set_basket_item;

  PROCEDURE remove_basket_item (p_actor IN VARCHAR2, p_basket_id IN NUMBER, p_commodity_id IN NUMBER) IS
    l_user app_user%ROWTYPE;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ADMIN', 'change basket items');
    DELETE FROM basket_item WHERE basket_id = p_basket_id AND commodity_id = p_commodity_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'That item is not in the basket.');
    END IF;
    pkg_security.log_action('BASKET_ITEM', p_basket_id || '/' || p_commodity_id, 'DELETE', 'removed', NULL);
    COMMIT;
  END remove_basket_item;

  PROCEDURE set_income (p_actor IN VARCHAR2, p_region_id IN NUMBER, p_ref_year IN NUMBER,
                        p_monthly_income IN NUMBER, p_source_name IN VARCHAR2, p_source_url IN VARCHAR2) IS
    l_user app_user%ROWTYPE;
    l_old  NUMBER;
    l_n    NUMBER;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ADMIN', 'change income references');
    IF p_monthly_income IS NULL OR p_monthly_income <= 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Monthly income must be greater than 0.');
    END IF;
    IF p_source_name IS NULL OR p_source_url IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'An income reference must name its source and link.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM region WHERE region_id = p_region_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Region ' || p_region_id || ' does not exist.');
    END IF;
    BEGIN
      SELECT monthly_income_rwf INTO l_old FROM income_reference
      WHERE region_id = p_region_id AND ref_year = p_ref_year;
      UPDATE income_reference
      SET    monthly_income_rwf = p_monthly_income, source_name = p_source_name, source_url = p_source_url
      WHERE  region_id = p_region_id AND ref_year = p_ref_year;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_old := NULL;
        INSERT INTO income_reference (region_id, ref_year, monthly_income_rwf, source_name, source_url)
        VALUES (p_region_id, p_ref_year, p_monthly_income, p_source_name, p_source_url);
    END;
    pkg_security.log_action('INCOME_REFERENCE', p_region_id || '/' || p_ref_year,
                            CASE WHEN l_old IS NULL THEN 'INSERT' ELSE 'UPDATE' END,
                            CASE WHEN l_old IS NULL THEN NULL ELSE 'income=' || l_old END,
                            'income=' || p_monthly_income);
    COMMIT;
  END set_income;
END pkg_catalog;
/

SHOW ERRORS


 SET SERVEROUTPUT ON
 BEGIN pkg_data_load.reset_loaded_data;
 END;
  /
DELETE FROM app_alert;   DELETE FROM basket_cost_monthly;   
COMMIT;
  --BEGIN pkg_data_load.run_full_load; END;
   /

BEGIN pkg_basket.calc_costs('analyst1');
END;
/
--4. Check the new primary key names:
SELECT table_name, constraint_name FROM user_constraints
WHERE constraint_type = 'P' ORDER BY table_name;
-- ===========================================================
