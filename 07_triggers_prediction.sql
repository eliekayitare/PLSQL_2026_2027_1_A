-- 07_triggers_prediction.sql
-- Author: GAJU Belyse | ID: 28915
-- EcoTrail: National Park Visitation & Seasonal Trend Analyzer

-- Trigger 2: a month above the park's limit creates or updates an alert
CREATE OR REPLACE TRIGGER trg_vs_capacity_alert
AFTER INSERT OR UPDATE OF visits ON visitation_stats
FOR EACH ROW
DECLARE
  v_limit capacity_thresholds.monthly_limit%TYPE;
BEGIN
  SELECT monthly_limit INTO v_limit
    FROM capacity_thresholds WHERE park_code = :NEW.park_code;
  IF :NEW.visits > v_limit THEN
    MERGE INTO capacity_alerts a
    USING (SELECT :NEW.park_code AS pc, :NEW.stat_year AS y, :NEW.stat_month AS m FROM dual) s
       ON (a.park_code = s.pc AND a.stat_year = s.y AND a.stat_month = s.m)
    WHEN MATCHED THEN UPDATE SET visits = :NEW.visits, monthly_limit = v_limit,
                                 alert_status = 'OPEN'
    WHEN NOT MATCHED THEN INSERT (park_code, stat_year, stat_month, visits, monthly_limit)
         VALUES (:NEW.park_code, :NEW.stat_year, :NEW.stat_month, :NEW.visits, v_limit);
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN NULL;
END;
/

-- Trigger 3: visits back under the limit closes the alert (automatic status update)
CREATE OR REPLACE TRIGGER trg_vs_alert_close
AFTER UPDATE OF visits ON visitation_stats
FOR EACH ROW
DECLARE
  v_limit capacity_thresholds.monthly_limit%TYPE;
BEGIN
  SELECT monthly_limit INTO v_limit
    FROM capacity_thresholds WHERE park_code = :NEW.park_code;
  IF :NEW.visits <= v_limit THEN
    UPDATE capacity_alerts SET alert_status = 'CLOSED'
     WHERE park_code = :NEW.park_code AND stat_year = :NEW.stat_year
       AND stat_month = :NEW.stat_month AND alert_status <> 'CLOSED';
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN NULL;
END;
/

-- Trigger 4: blocks threshold changes by anyone who is not an active admin
CREATE OR REPLACE TRIGGER trg_ct_block
BEFORE INSERT OR UPDATE ON capacity_thresholds
FOR EACH ROW
BEGIN
  pkg_access.check_access(:NEW.updated_by, 'SET_THRESHOLD');
END;
/

-- History
CREATE OR REPLACE TRIGGER trg_audit_thresholds
AFTER INSERT OR UPDATE OR DELETE ON capacity_thresholds
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
  VALUES ('CAPACITY_THRESHOLDS', v_action, NVL(:NEW.park_code, :OLD.park_code),
          'limit=' || :OLD.monthly_limit, 'limit=' || :NEW.monthly_limit);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE ON app_users
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
  VALUES ('APP_USERS', 'UPDATE', TO_CHAR(:OLD.user_id),
          'active=' || :OLD.is_active || ' role=' || :OLD.role_id,
          'active=' || :NEW.is_active || ' role=' || :NEW.role_id);
END;
/

-- Prediction: moving average vs linear regression, with back-test
CREATE OR REPLACE PACKAGE pkg_predict AS
  PROCEDURE next_year(p_user_id NUMBER, p_park VARCHAR2);
END pkg_predict;
/
CREATE OR REPLACE PACKAGE BODY pkg_predict AS
  c_last CONSTANT NUMBER := 2025;

  FUNCTION total_for(p_park VARCHAR2, p_year NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT NVL(SUM(visits), 0) INTO v FROM visitation_stats
     WHERE park_code = p_park AND stat_year = p_year;
    RETURN v;
  END total_for;

  FUNCTION reg_predict(p_park VARCHAR2, p_target NUMBER) RETURN NUMBER IS
    v_slope NUMBER; v_icpt NUMBER;
  BEGIN
    SELECT REGR_SLOPE(t, y), REGR_INTERCEPT(t, y) INTO v_slope, v_icpt
      FROM (SELECT stat_year AS y, SUM(visits) AS t FROM visitation_stats
             WHERE park_code = p_park
               AND stat_year BETWEEN p_target - 5 AND p_target - 1
             GROUP BY stat_year);
    IF v_slope IS NULL THEN
      RAISE_APPLICATION_ERROR(-20006, 'Not enough years of data for ' || p_park || '.');
    END IF;
    RETURN GREATEST(ROUND(v_slope * p_target + v_icpt), 0);
  END reg_predict;

  FUNCTION ma_predict(p_park VARCHAR2, p_target NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND((total_for(p_park, p_target - 1) + total_for(p_park, p_target - 2)
                + total_for(p_park, p_target - 3)) / 3);
  END ma_predict;

  PROCEDURE next_year(p_user_id NUMBER, p_park VARCHAR2) IS
    v_exists NUMBER; v_ma NUMBER; v_reg NUMBER;
    v_actual NUMBER; v_err_ma NUMBER; v_err_reg NUMBER; v_best NUMBER;
    v_share NUMBER; v_peak NUMBER; v_limit NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'PREDICT');
    SELECT COUNT(*) INTO v_exists FROM parks_sites WHERE park_code = p_park;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Park ' || p_park || ' does not exist.');
    END IF;
    v_ma  := ma_predict(p_park, c_last + 1);
    v_reg := reg_predict(p_park, c_last + 1);
    v_actual  := total_for(p_park, c_last);
    v_err_ma  := ABS(ma_predict(p_park, c_last)  - v_actual);
    v_err_reg := ABS(reg_predict(p_park, c_last) - v_actual);
    v_best    := CASE WHEN v_err_reg <= v_err_ma THEN v_reg ELSE v_ma END;

    DBMS_OUTPUT.PUT_LINE('Prediction for ' || p_park || ', year ' || (c_last + 1));
    DBMS_OUTPUT.PUT_LINE('  Moving average (3 yrs): ' || TO_CHAR(v_ma,  '999,999,999') || '  back-test error ' || TO_CHAR(v_err_ma,  '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('  Linear regression     : ' || TO_CHAR(v_reg, '999,999,999') || '  back-test error ' || TO_CHAR(v_err_reg, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('  Better method on ' || c_last || ': ' ||
                         CASE WHEN v_err_reg <= v_err_ma THEN 'regression' ELSE 'moving average' END);

    SELECT MAX(m) / NULLIF(SUM(m), 0) INTO v_share
      FROM (SELECT stat_month, SUM(visits) AS m FROM visitation_stats
             WHERE park_code = p_park AND stat_year = c_last GROUP BY stat_month);
    v_peak := ROUND(v_best * NVL(v_share, 0));
    BEGIN
      SELECT monthly_limit INTO v_limit FROM capacity_thresholds WHERE park_code = p_park;
      IF v_peak > v_limit THEN
        DBMS_OUTPUT.PUT_LINE('  WARNING: expected peak month ' || v_peak || ' exceeds the limit ' || v_limit || '.');
      ELSE
        DBMS_OUTPUT.PUT_LINE('  OK: expected peak month ' || v_peak || ' is within the limit ' || v_limit || '.');
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('  No threshold set for ' || p_park || ' (expected peak month ' || v_peak || ').');
    END;
  END next_year;
END pkg_predict;
/