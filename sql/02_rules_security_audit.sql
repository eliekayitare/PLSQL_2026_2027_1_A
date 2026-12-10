-- 02: business-rule constants/exceptions, security (roles) and audit helper

CREATE OR REPLACE PACKAGE pkg_rules AS
  -- Change a rule HERE, recompile, and the whole system follows (demo step 14).
  c_min_gap_days      CONSTANT NUMBER := 90;   -- R1 days between donations
  c_min_age           CONSTANT NUMBER := 18;   -- R6
  c_max_age           CONSTANT NUMBER := 65;   -- R6
  c_min_volume_ml     CONSTANT NUMBER := 350;  -- R7
  c_max_volume_ml     CONSTANT NUMBER := 550;  -- R7
  c_shelf_life_days   CONSTANT NUMBER := 35;   -- whole blood shelf life used for expiry date
  c_forecast_drop_pct CONSTANT NUMBER := 20;   -- forecast alert if prediction is this % below usual

  -- Error codes
  -- R4 -20001 inactive account      R5 -20002 role not allowed     R1 -20010 90-day gap
  -- R2 -20011 zero stock            R3 -20012 only admin deletes   R6 -20013 donor age
  -- R7 -20014 donation volume       R8 -20015 not enough stock to approve
  -- -20016 unknown user  -20017 wrong state  -20018 donation pending  -20019 too many units
  -- -20020 unknown value  -20021 donor not active
  e_inactive      EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive,      -20001);
  e_role          EXCEPTION; PRAGMA EXCEPTION_INIT(e_role,          -20002);
  e_gap           EXCEPTION; PRAGMA EXCEPTION_INIT(e_gap,           -20010);
  e_zero_stock    EXCEPTION; PRAGMA EXCEPTION_INIT(e_zero_stock,    -20011);
  e_admin_only    EXCEPTION; PRAGMA EXCEPTION_INIT(e_admin_only,    -20012);
  e_age           EXCEPTION; PRAGMA EXCEPTION_INIT(e_age,           -20013);
  e_volume        EXCEPTION; PRAGMA EXCEPTION_INIT(e_volume,        -20014);
  e_not_enough    EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_enough,    -20015);
END pkg_rules;
/

CREATE OR REPLACE PACKAGE pkg_security AS
  g_user_id  NUMBER;
  g_username VARCHAR2(40);
  g_role     VARCHAR2(30);
  -- Every action starts here: user must exist, be ACTIVE (R4) and have an allowed role (R5)
  PROCEDURE require_role(p_user_id IN NUMBER, p_allowed IN VARCHAR2, p_action IN VARCHAR2);
  FUNCTION  user_hospital(p_user_id IN NUMBER) RETURN NUMBER;
  FUNCTION  user_id_of(p_username IN VARCHAR2) RETURN NUMBER;
  PROCEDURE clear_user;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  PROCEDURE require_role(p_user_id IN NUMBER, p_allowed IN VARCHAR2, p_action IN VARCHAR2) IS
    l_status   app_users.status%TYPE;
    l_role     roles.role_name%TYPE;
    l_username app_users.username%TYPE;
  BEGIN
    clear_user;
    BEGIN
      SELECT u.status, r.role_name, u.username
        INTO l_status, l_role, l_username
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = p_user_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20016, 'Unknown user id ' || p_user_id || '.');
    END;
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin. (rule R4)');
    END IF;
    IF INSTR(',' || p_allowed || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || l_role || ' cannot ' || p_action || '. (rule R5)');
    END IF;
    g_user_id := p_user_id; g_username := l_username; g_role := l_role;
  END require_role;

  FUNCTION user_hospital(p_user_id IN NUMBER) RETURN NUMBER IS
    l_h NUMBER;
  BEGIN
    SELECT hospital_id INTO l_h FROM app_users WHERE user_id = p_user_id;
    RETURN l_h;
  END;

  FUNCTION user_id_of(p_username IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    SELECT user_id INTO l_id FROM app_users WHERE username = p_username;
    RETURN l_id;
  END;

  PROCEDURE clear_user IS
  BEGIN
    g_user_id := NULL; g_username := NULL; g_role := NULL;
  END;
END pkg_security;
/

CREATE OR REPLACE PACKAGE pkg_audit AS
  g_enabled BOOLEAN := TRUE;   -- switched off only during the bulk load (one LOAD entry is written instead)
  PROCEDURE log_event(p_action IN VARCHAR2, p_table IN VARCHAR2, p_record_id IN VARCHAR2,
                      p_new_value IN VARCHAR2 DEFAULT NULL);
END pkg_audit;
/

CREATE OR REPLACE PACKAGE BODY pkg_audit AS
  PROCEDURE log_event(p_action IN VARCHAR2, p_table IN VARCHAR2, p_record_id IN VARCHAR2,
                      p_new_value IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF NOT g_enabled THEN RETURN; END IF;
    INSERT INTO audit_log (changed_by, db_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.g_username, SYS_CONTEXT('USERENV','SESSION_USER'),
            p_action, p_table, p_record_id, SUBSTR(p_new_value, 1, 400));
  END log_event;
END pkg_audit;
/
