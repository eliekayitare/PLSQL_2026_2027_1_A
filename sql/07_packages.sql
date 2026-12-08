-- Creates pkg_users, pkg_records and pkg_alerts: the only way the app adds, changes, approves and closes data, with every business rule checked inside.

CREATE OR REPLACE PACKAGE pkg_users IS

  PROCEDURE create_user (p_admin_id     IN  NUMBER,
                         p_username     IN  VARCHAR2,
                         p_full_name    IN  VARCHAR2,
                         p_organisation IN  VARCHAR2,
                         p_role_name    IN  VARCHAR2,
                         p_new_user_id  OUT NUMBER);

  PROCEDURE set_status (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2);

  PROCEDURE login (p_username  IN  VARCHAR2,
                   p_user_id   OUT NUMBER,
                   p_full_name OUT VARCHAR2,
                   p_role_name OUT VARCHAR2);

END pkg_users;
/

CREATE OR REPLACE PACKAGE BODY pkg_users IS

  PROCEDURE create_user (p_admin_id     IN  NUMBER,
                         p_username     IN  VARCHAR2,
                         p_full_name    IN  VARCHAR2,
                         p_organisation IN  VARCHAR2,
                         p_role_name    IN  VARCHAR2,
                         p_new_user_id  OUT NUMBER) IS
    v_role_id roles.role_id%TYPE;
  BEGIN
    pkg_rules.check_access(p_admin_id, 'MANAGE_USERS');

    IF TRIM(p_username) IS NULL OR TRIM(p_full_name) IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Username and full name are required');
    END IF;

    BEGIN
      SELECT role_id INTO v_role_id FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'Unknown role ' || p_role_name);
    END;

    INSERT INTO users (username, full_name, organisation, role_id, created_by)
    VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), TRIM(p_organisation), v_role_id, p_admin_id)
    RETURNING user_id INTO p_new_user_id;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_duplicate, 'Username ' || p_username || ' is already taken');
  END create_user;

  PROCEDURE set_status (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_rules.check_access(p_admin_id, 'MANAGE_USERS');

    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Status must be ACTIVE or INACTIVE');
    END IF;

    IF p_user_id = p_admin_id AND UPPER(p_status) = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule4, 'Rule 4: an admin cannot deactivate their own account');
    END IF;

    UPDATE users SET status = UPPER(p_status) WHERE user_id = p_user_id;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'User ' || p_user_id || ' does not exist');
    END IF;
  END set_status;

  PROCEDURE login (p_username  IN  VARCHAR2,
                   p_user_id   OUT NUMBER,
                   p_full_name OUT VARCHAR2,
                   p_role_name OUT VARCHAR2) IS
    v_status users.status%TYPE;
  BEGIN
    SELECT u.user_id, u.full_name, r.role_name, u.status
    INTO   p_user_id, p_full_name, p_role_name, v_status
    FROM   users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = LOWER(TRIM(p_username));

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_inactive, 'Rule 4: your account is inactive. Contact the admin.');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'No account with the username ' || p_username);
  END login;

END pkg_users;
/

CREATE OR REPLACE PACKAGE pkg_records IS

  PROCEDURE add_record (p_user_id    IN  NUMBER,
                        p_item_id    IN  NUMBER,
                        p_year       IN  NUMBER,
                        p_area       IN  NUMBER,
                        p_production IN  NUMBER,
                        p_stocks     IN  NUMBER,
                        p_record_id  OUT NUMBER);

  PROCEDURE update_record (p_user_id    IN NUMBER,
                           p_record_id  IN NUMBER,
                           p_area       IN NUMBER,
                           p_production IN NUMBER,
                           p_stocks     IN NUMBER);

  PROCEDURE approve_record (p_user_id IN NUMBER, p_record_id IN NUMBER);

  PROCEDURE mark_yield_jumps (p_user_id IN NUMBER, p_marked OUT NUMBER);

END pkg_records;
/

CREATE OR REPLACE PACKAGE BODY pkg_records IS

  FUNCTION item_type_of (p_item_id IN NUMBER) RETURN VARCHAR2 IS
    v_type items.item_type%TYPE;
  BEGIN
    SELECT item_type INTO v_type FROM items WHERE item_id = p_item_id;
    RETURN v_type;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'Item ' || p_item_id || ' does not exist');
  END item_type_of;

  PROCEDURE check_values (p_item_id IN NUMBER, p_area IN NUMBER, p_production IN NUMBER, p_stocks IN NUMBER) IS
    v_type items.item_type%TYPE := item_type_of(p_item_id);
  BEGIN
    IF p_area < 0 OR p_production < 0 OR p_stocks < 0 THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule1, 'Rule 1: area, production and stocks cannot be negative');
    END IF;

    IF p_area IS NULL AND p_production IS NULL AND p_stocks IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'A record needs at least one value');
    END IF;

    IF v_type = 'CROP' THEN
      IF p_production IS NOT NULL AND p_area IS NULL THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule1, 'Rule 1: crop production requires harvested area');
      END IF;
      IF p_area = 0 AND p_production > 0 THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule1, 'Rule 1: crop production above 0 needs harvested area above 0');
      END IF;
      IF p_stocks IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Crops do not have stocks');
      END IF;
    ELSIF p_area IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Only crops have harvested area');
    END IF;
  END check_values;

  FUNCTION is_yield_jump (p_record_id IN NUMBER) RETURN BOOLEAN IS
    v_yield      production_records.yield%TYPE;
    v_prev_yield production_records.yield%TYPE;
  BEGIN
    SELECT cur.yield, prev.yield
    INTO   v_yield, v_prev_yield
    FROM   production_records cur
    LEFT JOIN production_records prev
           ON prev.item_id = cur.item_id AND prev.year = cur.year - 1
    WHERE  cur.record_id = p_record_id;

    RETURN v_yield > 0 AND v_prev_yield > 0
           AND (v_yield / v_prev_yield > pkg_rules.c_yield_jump_ratio
                OR v_prev_yield / v_yield > pkg_rules.c_yield_jump_ratio);
  END is_yield_jump;

  PROCEDURE set_review_status (p_record_id IN NUMBER) IS
  BEGIN
    IF is_yield_jump(p_record_id) THEN
      UPDATE production_records SET status = 'NEEDS_REVIEW' WHERE record_id = p_record_id;
    END IF;
  END set_review_status;

  PROCEDURE add_record (p_user_id    IN  NUMBER,
                        p_item_id    IN  NUMBER,
                        p_year       IN  NUMBER,
                        p_area       IN  NUMBER,
                        p_production IN  NUMBER,
                        p_stocks     IN  NUMBER,
                        p_record_id  OUT NUMBER) IS
  BEGIN
    pkg_rules.check_access(p_user_id, 'ADD_RECORD');

    IF p_year IS NULL OR p_year NOT BETWEEN pkg_rules.c_first_year AND pkg_rules.c_last_year THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input,
        'Year must be between ' || pkg_rules.c_first_year || ' and ' || pkg_rules.c_last_year);
    END IF;

    check_values(p_item_id, p_area, p_production, p_stocks);

    INSERT INTO production_records (item_id, year, area_harvested, production, stocks, created_by)
    VALUES (p_item_id, p_year, p_area, p_production, p_stocks, p_user_id)
    RETURNING record_id INTO p_record_id;

    set_review_status(p_record_id);
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_duplicate,
        'A record for item ' || p_item_id || ' and year ' || p_year || ' already exists');
  END add_record;

  PROCEDURE update_record (p_user_id    IN NUMBER,
                           p_record_id  IN NUMBER,
                           p_area       IN NUMBER,
                           p_production IN NUMBER,
                           p_stocks     IN NUMBER) IS
    v_item_id production_records.item_id%TYPE;
  BEGIN
    pkg_rules.check_access(p_user_id, 'UPDATE_RECORD');

    BEGIN
      SELECT item_id INTO v_item_id FROM production_records WHERE record_id = p_record_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'Record ' || p_record_id || ' does not exist');
    END;

    check_values(v_item_id, p_area, p_production, p_stocks);

    UPDATE production_records
    SET    area_flag       = DECODE(p_area, area_harvested, area_flag, NULL),
           production_flag = DECODE(p_production, production, production_flag, NULL),
           stocks_flag     = DECODE(p_stocks, stocks, stocks_flag, NULL),
           area_harvested  = p_area,
           production      = p_production,
           stocks          = p_stocks,
           updated_by      = p_user_id,
           updated_at      = SYSTIMESTAMP
    WHERE  record_id = p_record_id;

    set_review_status(p_record_id);
  END update_record;

  PROCEDURE approve_record (p_user_id IN NUMBER, p_record_id IN NUMBER) IS
    v_status production_records.status%TYPE;
  BEGIN
    pkg_rules.check_access(p_user_id, 'APPROVE_RECORD');

    BEGIN
      SELECT status INTO v_status FROM production_records WHERE record_id = p_record_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'Record ' || p_record_id || ' does not exist');
    END;

    IF v_status = 'APPROVED' THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Record ' || p_record_id || ' is already approved');
    END IF;

    UPDATE production_records
    SET    status      = 'APPROVED',
           approved_by = p_user_id,
           approved_at = SYSTIMESTAMP
    WHERE  record_id = p_record_id;
  END approve_record;

  PROCEDURE mark_yield_jumps (p_user_id IN NUMBER, p_marked OUT NUMBER) IS
  BEGIN
    pkg_rules.check_access(p_user_id, 'UPDATE_RECORD');

    UPDATE production_records
    SET    status = 'NEEDS_REVIEW'
    WHERE  status = 'PENDING_REVIEW'
    AND    record_id IN (
             SELECT record_id
             FROM  (SELECT record_id, year, yield,
                           LAG(yield) OVER (PARTITION BY item_id ORDER BY year) AS prev_yield,
                           LAG(year)  OVER (PARTITION BY item_id ORDER BY year) AS prev_year
                    FROM   production_records
                    WHERE  yield > 0)
             WHERE  prev_year = year - 1
             AND   (yield / prev_yield > pkg_rules.c_yield_jump_ratio
                    OR prev_yield / yield > pkg_rules.c_yield_jump_ratio));

    p_marked := SQL%ROWCOUNT;
  END mark_yield_jumps;

END pkg_records;
/

CREATE OR REPLACE PACKAGE pkg_alerts IS

  PROCEDURE set_thresholds (p_user_id IN NUMBER, p_drop_pct IN NUMBER, p_gap_pct IN NUMBER);

  FUNCTION drop_threshold RETURN NUMBER;

  FUNCTION forecast_gap RETURN NUMBER;

  PROCEDURE check_record (p_record_id IN NUMBER);

  PROCEDURE scan_alerts (p_user_id IN NUMBER, p_from_year IN NUMBER, p_created OUT NUMBER);

  PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_note IN VARCHAR2);

END pkg_alerts;
/

CREATE OR REPLACE PACKAGE BODY pkg_alerts IS

  PROCEDURE set_thresholds (p_user_id IN NUMBER, p_drop_pct IN NUMBER, p_gap_pct IN NUMBER) IS
  BEGIN
    pkg_rules.check_access(p_user_id, 'SET_THRESHOLD');

    IF p_drop_pct IS NULL OR p_gap_pct IS NULL
       OR p_drop_pct NOT BETWEEN pkg_rules.c_min_threshold_pct AND pkg_rules.c_max_threshold_pct
       OR p_gap_pct  NOT BETWEEN pkg_rules.c_min_threshold_pct AND pkg_rules.c_max_threshold_pct THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule3,
        'Rule 3: thresholds must be between ' || pkg_rules.c_min_threshold_pct
        || ' and ' || pkg_rules.c_max_threshold_pct || ' percent');
    END IF;

    INSERT INTO alert_settings (drop_threshold_pct, forecast_gap_pct, updated_by)
    VALUES (p_drop_pct, p_gap_pct, p_user_id);
  END set_thresholds;

  FUNCTION drop_threshold RETURN NUMBER IS
    v_pct alert_settings.drop_threshold_pct%TYPE;
  BEGIN
    SELECT drop_threshold_pct INTO v_pct
    FROM   alert_settings
    ORDER BY setting_id DESC
    FETCH FIRST 1 ROW ONLY;
    RETURN v_pct;
  END drop_threshold;

  FUNCTION forecast_gap RETURN NUMBER IS
    v_pct alert_settings.forecast_gap_pct%TYPE;
  BEGIN
    SELECT forecast_gap_pct INTO v_pct
    FROM   alert_settings
    ORDER BY setting_id DESC
    FETCH FIRST 1 ROW ONLY;
    RETURN v_pct;
  END forecast_gap;

  PROCEDURE check_record (p_record_id IN NUMBER) IS
    v_item_id  production_records.item_id%TYPE;
    v_year     production_records.year%TYPE;
    v_measure  alerts.measure%TYPE;
    v_current  NUMBER;
    v_previous NUMBER;
    v_drop     NUMBER;
    v_forecast NUMBER;
    v_gap      NUMBER;
  BEGIN
    SELECT cur.item_id,
           cur.year,
           CASE i.item_type WHEN 'CROP' THEN 'YIELD' WHEN 'LIVE_ANIMAL' THEN 'STOCKS' ELSE 'PRODUCTION' END,
           CASE i.item_type WHEN 'CROP' THEN cur.yield  WHEN 'LIVE_ANIMAL' THEN cur.stocks  ELSE cur.production  END,
           CASE i.item_type WHEN 'CROP' THEN prev.yield WHEN 'LIVE_ANIMAL' THEN prev.stocks ELSE prev.production END
    INTO   v_item_id, v_year, v_measure, v_current, v_previous
    FROM   production_records cur
    JOIN   items i ON i.item_id = cur.item_id
    LEFT JOIN production_records prev
           ON prev.item_id = cur.item_id AND prev.year = cur.year - 1
    WHERE  cur.record_id = p_record_id;

    IF v_previous > 0 AND v_current IS NOT NULL THEN
      v_drop := ROUND((v_previous - v_current) / v_previous * 100, 2);

      IF v_drop >= drop_threshold THEN
        INSERT INTO alerts (item_id, record_id, alert_year, alert_type, measure,
                            compared_value, current_value, drop_pct)
        SELECT v_item_id, p_record_id, v_year, 'YEARLY_DROP', v_measure, v_previous, v_current, v_drop
        FROM   dual
        WHERE  NOT EXISTS (SELECT 1 FROM alerts
                           WHERE  record_id = p_record_id
                           AND    alert_type = 'YEARLY_DROP'
                           AND    status = 'OPEN');
      END IF;
    END IF;

    SELECT MAX(predicted_value) INTO v_forecast
    FROM   forecasts
    WHERE  item_id = v_item_id AND forecast_year = v_year AND measure = v_measure;

    IF v_forecast > 0 AND v_current IS NOT NULL THEN
      v_gap := ROUND((v_forecast - v_current) / v_forecast * 100, 2);

      IF v_gap >= forecast_gap THEN
        INSERT INTO alerts (item_id, record_id, alert_year, alert_type, measure,
                            compared_value, current_value, drop_pct)
        SELECT v_item_id, p_record_id, v_year, 'BELOW_FORECAST', v_measure, v_forecast, v_current, v_gap
        FROM   dual
        WHERE  NOT EXISTS (SELECT 1 FROM alerts
                           WHERE  record_id = p_record_id
                           AND    alert_type = 'BELOW_FORECAST'
                           AND    status = 'OPEN');
      END IF;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END check_record;

  PROCEDURE scan_alerts (p_user_id IN NUMBER, p_from_year IN NUMBER, p_created OUT NUMBER) IS
    v_before PLS_INTEGER;
    v_after  PLS_INTEGER;
  BEGIN
    pkg_rules.check_access(p_user_id, 'RUN_LOAD');

    SELECT COUNT(*) INTO v_before FROM alerts;

    FOR r IN (SELECT record_id
              FROM   production_records
              WHERE  year >= NVL(p_from_year, pkg_rules.c_first_year)) LOOP
      check_record(r.record_id);
    END LOOP;

    SELECT COUNT(*) INTO v_after FROM alerts;
    p_created := v_after - v_before;
  END scan_alerts;

  PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_note IN VARCHAR2) IS
    v_status alerts.status%TYPE;
  BEGIN
    pkg_rules.check_access(p_user_id, 'CLOSE_ALERT');

    IF p_note IS NULL OR LENGTH(TRIM(p_note)) < pkg_rules.c_min_note_length THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_rule7,
        'Rule 7: an action note of at least ' || pkg_rules.c_min_note_length
        || ' characters is required to close an alert');
    END IF;

    BEGIN
      SELECT status INTO v_status FROM alerts WHERE alert_id = p_alert_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_rules.c_err_not_found, 'Alert ' || p_alert_id || ' does not exist');
    END;

    IF v_status = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(pkg_rules.c_err_bad_input, 'Alert ' || p_alert_id || ' is already closed');
    END IF;

    UPDATE alerts
    SET    action_note = TRIM(p_note),
           closed_by   = p_user_id
    WHERE  alert_id = p_alert_id;
  END close_alert;

END pkg_alerts;
/

SHOW ERRORS
