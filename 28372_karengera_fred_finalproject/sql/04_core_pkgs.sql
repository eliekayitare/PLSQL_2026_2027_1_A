-- 04_core_pkgs.sql
-- kb_err_pkg = error codes + my own exceptions
-- kb_sec_pkg = checks the user role / active status before any action

-- kb_err_pkg
CREATE OR REPLACE PACKAGE kb_err_pkg IS
  -- access errors
  c_user_not_found    CONSTANT PLS_INTEGER := -20001;
  c_user_inactive     CONSTANT PLS_INTEGER := -20002;
  c_not_allowed       CONSTANT PLS_INTEGER := -20003;
  c_wrong_sector      CONSTANT PLS_INTEGER := -20004;
  -- data / rule errors
  c_bad_area          CONSTANT PLS_INTEGER := -20010;
  c_bad_height        CONSTANT PLS_INTEGER := -20011;
  c_bad_type          CONSTANT PLS_INTEGER := -20012;
  c_bad_sector        CONSTANT PLS_INTEGER := -20013;
  c_duplicate         CONSTANT PLS_INTEGER := -20014;
  c_not_found         CONSTANT PLS_INTEGER := -20015;
  c_last_admin        CONSTANT PLS_INTEGER := -20016;
  c_bad_value         CONSTANT PLS_INTEGER := -20017;

  e_user_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_not_found, -20001);
  e_user_inactive   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_inactive,  -20002);
  e_not_allowed     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_allowed,    -20003);
  e_wrong_sector    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_wrong_sector,   -20004);
  e_bad_area        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_area,       -20010);
  e_bad_height      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_height,     -20011);
  e_bad_type        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_type,       -20012);
  e_bad_sector      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_sector,     -20013);
  e_duplicate       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_duplicate,      -20014);
  e_not_found       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_found,      -20015);
  e_last_admin      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_last_admin,     -20016);
  e_bad_value       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_value,      -20017);

  -- raise with my message
  PROCEDURE raise_err(p_code IN PLS_INTEGER, p_message IN VARCHAR2);

  -- removes the ORA-20xxx: part so the message is readable
  FUNCTION clean_message(p_sqlerrm IN VARCHAR2) RETURN VARCHAR2;
END kb_err_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_err_pkg IS
  PROCEDURE raise_err(p_code IN PLS_INTEGER, p_message IN VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code, p_message);
  END raise_err;

  FUNCTION clean_message(p_sqlerrm IN VARCHAR2) RETURN VARCHAR2 IS
    v_msg VARCHAR2(4000) := p_sqlerrm;
  BEGIN
    -- first line only
    IF INSTR(v_msg, CHR(10)) > 0 THEN
      v_msg := SUBSTR(v_msg, 1, INSTR(v_msg, CHR(10)) - 1);
    END IF;
    IF REGEXP_LIKE(v_msg, '^ORA-20[0-9]{3}: ') THEN
      v_msg := SUBSTR(v_msg, 12);
    END IF;
    RETURN v_msg;
  END clean_message;
END kb_err_pkg;
/

-- kb_sec_pkg
-- every procedure calls check_access first so it works the same from
-- sql developer or from a website.
-- MANAGE_USERS, LOAD_DATA, VIEW_AUDIT = admin only
-- RUN_FORECAST = admin and planner, VIEW_REPORTS = everyone
-- EDIT_BUILDING = inspector, only in his sector
CREATE OR REPLACE PACKAGE kb_sec_pkg IS
  -- current user, the audit triggers read this
  g_current_user  app_users.username%TYPE;
  -- true during the big load so triggers skip
  g_bulk_mode     BOOLEAN := FALSE;

  PROCEDURE check_access(p_username  IN VARCHAR2,
                         p_action    IN VARCHAR2,
                         p_sector_id IN NUMBER DEFAULT NULL);

  FUNCTION get_user_id(p_username IN VARCHAR2) RETURN NUMBER;
  FUNCTION get_role(p_username IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION current_actor RETURN VARCHAR2;
END kb_sec_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_sec_pkg IS

  PROCEDURE check_access(p_username  IN VARCHAR2,
                         p_action    IN VARCHAR2,
                         p_sector_id IN NUMBER DEFAULT NULL) IS
    v_role    roles.role_name%TYPE;
    v_active  app_users.is_active%TYPE;
    v_sector  app_users.sector_id%TYPE;
    v_ok      BOOLEAN := FALSE;
  BEGIN
    -- user exists?
    BEGIN
      SELECT r.role_name, u.is_active, u.sector_id
        INTO v_role, v_active, v_sector
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.username = LOWER(TRIM(p_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        kb_err_pkg.raise_err(kb_err_pkg.c_user_not_found,
          'User "' || p_username || '" does not exist.');
    END;

    -- inactive = blocked
    IF v_active = 'N' THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_user_inactive,
        'Account "' || p_username || '" is inactive. Contact an administrator.');
    END IF;

    -- is the role allowed
    CASE UPPER(p_action)
      WHEN 'MANAGE_USERS'  THEN v_ok := v_role = 'ADMIN';
      WHEN 'LOAD_DATA'     THEN v_ok := v_role = 'ADMIN';
      WHEN 'VIEW_AUDIT'    THEN v_ok := v_role = 'ADMIN';
      WHEN 'RUN_FORECAST'  THEN v_ok := v_role IN ('ADMIN','PLANNER');
      WHEN 'VIEW_REPORTS'  THEN v_ok := v_role IN ('ADMIN','PLANNER','INSPECTOR');
      WHEN 'EDIT_BUILDING' THEN v_ok := v_role = 'INSPECTOR';
      ELSE v_ok := FALSE;
    END CASE;

    IF NOT v_ok THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_not_allowed,
        'Access denied: role ' || v_role || ' cannot perform ' || UPPER(p_action) || '.');
    END IF;

    -- inspector outside his sector
    IF UPPER(p_action) = 'EDIT_BUILDING' AND p_sector_id IS NOT NULL
       AND p_sector_id <> v_sector THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_wrong_sector,
        'Access denied: this building is outside your assigned sector.');
    END IF;

    g_current_user := LOWER(TRIM(p_username));
  END check_access;

  FUNCTION get_user_id(p_username IN VARCHAR2) RETURN NUMBER IS
    v_id app_users.user_id%TYPE;
  BEGIN
    SELECT user_id INTO v_id FROM app_users WHERE username = LOWER(TRIM(p_username));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_user_not_found,
        'User "' || p_username || '" does not exist.');
  END get_user_id;

  FUNCTION get_role(p_username IN VARCHAR2) RETURN VARCHAR2 IS
    v_role roles.role_name%TYPE;
  BEGIN
    SELECT r.role_name INTO v_role
      FROM app_users u JOIN roles r ON r.role_id = u.role_id
     WHERE u.username = LOWER(TRIM(p_username));
    RETURN v_role;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END get_role;

  FUNCTION current_actor RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_current_user, LOWER(USER));
  END current_actor;

END kb_sec_pkg;
/
