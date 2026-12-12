
-- =====================================================================
-- JailWatch | 04_pkg_errors_security.sql
-- Run this script as JAILWATCH.
--
-- ERR_PKG handles errors and displays messages that are easy to understand.
-- SEC_PKG manages user login, permissions, access limits, and audit records.
--
-- How the security system works:
-- 1. A user must log in before using the application.
--    Example: EXEC jw_app.login('analyst_tx');
--
-- 2. Before performing an action, the system checks whether the user
--    is active and has permission to perform that action.
--    It checks the account again each time to make sure inactive users
--    cannot continue working in an already open session.
--
-- 3. Database triggers also prevent users from changing important
--    tables directly without logging in through the application.
--
-- If a website uses this database, it must log in at the beginning
-- of every request.
-- =====================================================================

SET DEFINE OFF

CREATE OR REPLACE PACKAGE err_pkg AS
  -- Errors related to login and user permissions
  e_not_logged_in      EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_logged_in,     -20001);
  e_unknown_user       EXCEPTION; PRAGMA EXCEPTION_INIT(e_unknown_user,      -20002);
  e_inactive_user      EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive_user,     -20003);
  e_permission_denied  EXCEPTION; PRAGMA EXCEPTION_INIT(e_permission_denied, -20004);
  e_out_of_scope       EXCEPTION; PRAGMA EXCEPTION_INIT(e_out_of_scope,      -20005);

  -- Errors related to facilities and daily prisoner counts
  e_facility_not_found EXCEPTION; PRAGMA EXCEPTION_INIT(e_facility_not_found,-20010);
  e_facility_closed    EXCEPTION; PRAGMA EXCEPTION_INIT(e_facility_closed,   -20011);
  e_invalid_count      EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_count,     -20012);
  e_duplicate_count    EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate_count,   -20013);
  e_future_date        EXCEPTION; PRAGMA EXCEPTION_INIT(e_future_date,       -20014);
  e_count_not_found    EXCEPTION; PRAGMA EXCEPTION_INIT(e_count_not_found,   -20015);
  e_jump_needs_note    EXCEPTION; PRAGMA EXCEPTION_INIT(e_jump_needs_note,   -20016);
  e_delete_blocked     EXCEPTION; PRAGMA EXCEPTION_INIT(e_delete_blocked,    -20017);
  e_direct_dml         EXCEPTION; PRAGMA EXCEPTION_INIT(e_direct_dml,        -20018);

  -- Errors related to facility capacity
  e_invalid_capacity   EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_capacity,  -20020);
  e_reason_required    EXCEPTION; PRAGMA EXCEPTION_INIT(e_reason_required,   -20021);

  -- Errors related to system alerts
  e_alert_not_found    EXCEPTION; PRAGMA EXCEPTION_INIT(e_alert_not_found,   -20030);
  e_bad_alert_change   EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_alert_change,  -20031);

  -- Errors related to managing application users
  e_user_exists        EXCEPTION; PRAGMA EXCEPTION_INIT(e_user_exists,       -20040);
  e_invalid_role       EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_role,      -20041);
  e_last_admin         EXCEPTION; PRAGMA EXCEPTION_INIT(e_last_admin,        -20042);

  -- Errors related to forecasts, data loading, and AI features
  e_not_enough_history EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_enough_history,-20050);
  e_batch_not_found    EXCEPTION; PRAGMA EXCEPTION_INIT(e_batch_not_found,   -20060);
  e_load_failed        EXCEPTION; PRAGMA EXCEPTION_INIT(e_load_failed,       -20061);
  e_ai_unavailable     EXCEPTION; PRAGMA EXCEPTION_INIT(e_ai_unavailable,    -20090);
  e_bad_question       EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_question,      -20091);

  -- Displays an error using the given error number and message
  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_message IN VARCHAR2);

  -- Converts Oracle errors into messages that are easier to understand
  FUNCTION friendly(p_sqlcode IN PLS_INTEGER, p_sqlerrm IN VARCHAR2) RETURN VARCHAR2;
END err_pkg;
/

CREATE OR REPLACE PACKAGE BODY err_pkg AS

  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_message IN VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code, 'JW' || ABS(p_code) || ': ' || p_message);
  END raise_error;

  FUNCTION friendly(p_sqlcode IN PLS_INTEGER, p_sqlerrm IN VARCHAR2) RETURN VARCHAR2 IS
    l_msg VARCHAR2(4000);
  BEGIN
    IF p_sqlcode BETWEEN -20999 AND -20000 THEN
      -- Display our own error message without the extra Oracle error details
      l_msg := REGEXP_SUBSTR(p_sqlerrm, 'JW[0-9]+: [^' || CHR(10) || ']*');
      RETURN NVL(l_msg, p_sqlerrm);
    ELSIF p_sqlcode = -1 THEN
      RETURN 'This record already exists (unique rule broken).';
    ELSIF p_sqlcode = -2290 THEN
      RETURN 'A value breaks a table rule (check constraint): ' || p_sqlerrm;
    ELSIF p_sqlcode = -2291 THEN
      RETURN 'A referenced record does not exist (foreign key): ' || p_sqlerrm;
    ELSIF p_sqlcode = -1400 THEN
      RETURN 'A required value is missing: ' || p_sqlerrm;
    END IF;
    RETURN p_sqlerrm;
  END friendly;
END err_pkg;
/

CREATE OR REPLACE PACKAGE sec_pkg AS

  -- This is TRUE only when ETL_PKG is loading many records at once.
  -- It allows triggers to skip some checks for each individual row.
  g_bulk_mode BOOLEAN := FALSE;

  -- Procedures and functions used to manage user sessions
  PROCEDURE login (p_username IN VARCHAR2);
  PROCEDURE logout;
  FUNCTION  is_logged_in     RETURN BOOLEAN;
  FUNCTION  current_user_id  RETURN NUMBER;
  FUNCTION  current_username RETURN VARCHAR2;   -- Returns the app user or database user
  FUNCTION  current_role     RETURN VARCHAR2;

  -- Checks whether a user is allowed to perform an action.
  -- It checks login status, account status, permissions, and access limits.
  PROCEDURE require (p_action      IN VARCHAR2,
                     p_facility_id IN NUMBER   DEFAULT NULL,
                     p_state_code  IN VARCHAR2 DEFAULT NULL);

  -- Used by triggers to stop direct database changes without a login
  PROCEDURE assert_session(p_table IN VARCHAR2);

  -- Records changes made in the database for future reference
  PROCEDURE log_audit (p_table IN VARCHAR2, p_key IN VARCHAR2, p_action IN VARCHAR2,
                       p_column IN VARCHAR2 DEFAULT NULL, p_old IN VARCHAR2 DEFAULT NULL,
                       p_new IN VARCHAR2 DEFAULT NULL, p_note IN VARCHAR2 DEFAULT NULL);

  -- Records denied actions even when the main transaction is rolled back
  PROCEDURE log_denied (p_action IN VARCHAR2, p_note IN VARCHAR2);
END sec_pkg;
/

CREATE OR REPLACE PACKAGE BODY sec_pkg AS

  g_user_id   app_users.user_id%TYPE;
  g_username  app_users.username%TYPE;

  FUNCTION is_logged_in RETURN BOOLEAN IS BEGIN RETURN g_user_id IS NOT NULL; END;
  FUNCTION current_user_id RETURN NUMBER IS BEGIN RETURN g_user_id; END;

  FUNCTION current_username RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_username, 'DB:' || SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END;

  FUNCTION current_role RETURN VARCHAR2 IS
    l_role app_users.role_code%TYPE;
  BEGIN
    IF g_user_id IS NULL THEN RETURN NULL; END IF;
    SELECT role_code INTO l_role FROM app_users WHERE user_id = g_user_id;
    RETURN l_role;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END current_role;

  -- Saves information about changes made to database records
  PROCEDURE log_audit (p_table IN VARCHAR2, p_key IN VARCHAR2, p_action IN VARCHAR2,
                       p_column IN VARCHAR2 DEFAULT NULL, p_old IN VARCHAR2 DEFAULT NULL,
                       p_new IN VARCHAR2 DEFAULT NULL, p_note IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (table_name, record_key, action, column_name, old_value, new_value,
                           user_id, changed_by, note)
    VALUES (p_table, SUBSTR(p_key, 1, 100), p_action, p_column, SUBSTR(p_old, 1, 400),
            SUBSTR(p_new, 1, 400), g_user_id, current_username, SUBSTR(p_note, 1, 400));
  END log_audit;

  -- Saves denied actions separately so the record remains even after a rollback
  PROCEDURE log_denied (p_action IN VARCHAR2, p_note IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO audit_log (table_name, record_key, action, user_id, changed_by, note)
    VALUES ('APP_ACTIONS', p_action, 'DENIED', g_user_id,
            current_username, SUBSTR(p_note, 1, 400));
    COMMIT;
  END log_denied;

  -- Checks the username and allows active users to log in
  PROCEDURE login (p_username IN VARCHAR2) IS
    l_user app_users%ROWTYPE;
  BEGIN
    g_user_id := NULL; g_username := NULL;
    BEGIN
      SELECT * INTO l_user FROM app_users WHERE username = LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      log_denied('LOGIN', 'Unknown username ' || p_username);
      err_pkg.raise_error(-20002, 'User "' || p_username || '" does not exist.');
    END;

    -- Stop the login if the account has been deactivated
    IF l_user.is_active = 'N' THEN
      log_denied('LOGIN', 'Inactive account ' || l_user.username);
      err_pkg.raise_error(-20003, 'Account "' || l_user.username ||
        '" is INACTIVE. An inactive user cannot do any action. Ask an administrator.');
    END IF;

    -- Store the logged-in user's details in the current session
    g_user_id  := l_user.user_id;
    g_username := l_user.username;
    DBMS_SESSION.SET_IDENTIFIER(l_user.username);

    -- Record the successful login
    log_audit('APP_USERS', l_user.username, 'LOGIN', p_note => 'Role ' || l_user.role_code);
    COMMIT;
  END login;

  -- Clears the current user's login details
  PROCEDURE logout IS
  BEGIN
    g_user_id := NULL; g_username := NULL;
    DBMS_SESSION.CLEAR_IDENTIFIER;
  END logout;

  -- Checks whether the current user can perform the requested action
  PROCEDURE require (p_action      IN VARCHAR2,
                     p_facility_id IN NUMBER   DEFAULT NULL,
                     p_state_code  IN VARCHAR2 DEFAULT NULL) IS
    l_user     app_users%ROWTYPE;
    l_is_write app_actions.is_write%TYPE;
    l_desc     app_actions.description%TYPE;
    l_allowed  PLS_INTEGER;
    l_state    VARCHAR2(10) := p_state_code;
  BEGIN

    -- A user must be logged in before performing any action
    IF g_user_id IS NULL THEN
      log_denied(p_action, 'Not logged in');
      err_pkg.raise_error(-20001, 'Nobody is logged in. Run: EXEC jw_app.login(''your_username'');');
    END IF;

    BEGIN
      -- Read the user's latest account details from the database
      SELECT * INTO l_user FROM app_users WHERE user_id = g_user_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20002, 'Your user account no longer exists.');
    END;

    -- Do not allow users whose accounts have been deactivated
    IF l_user.is_active = 'N' THEN
      log_denied(p_action, 'Inactive account ' || l_user.username);
      err_pkg.raise_error(-20003, 'Account "' || l_user.username ||
        '" is INACTIVE. An inactive user cannot do any action.');
    END IF;

    BEGIN
      -- Get the details of the action being requested
      SELECT is_write, description INTO l_is_write, l_desc FROM app_actions WHERE action_code = p_action;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20004, 'Unknown action ' || p_action || '.');
    END;

    -- Check whether the user's role has permission to perform this action
    SELECT COUNT(*) INTO l_allowed
      FROM role_permissions WHERE role_code = l_user.role_code AND action_code = p_action;
    IF l_allowed = 0 THEN
      log_denied(p_action, l_user.username || ' (' || l_user.role_code || ') tried ' || p_action);
      err_pkg.raise_error(-20004, 'Permission denied: role ' || l_user.role_code ||
        ' is not allowed to "' || l_desc || '".');
    END IF;

    -- Access limits are checked for changes only.
    -- All users are allowed to read information from every state and facility.
    IF l_is_write = 'Y' THEN

      -- A jail manager can only make changes to their assigned facility
      IF l_user.role_code = 'JAIL_MANAGER' AND p_facility_id IS NOT NULL
         AND p_facility_id <> l_user.facility_id THEN
        log_denied(p_action, l_user.username || ' tried to act on facility ' || p_facility_id);
        err_pkg.raise_error(-20005, 'Out of scope: you manage only facility #' || l_user.facility_id ||
          ' and cannot change facility #' || p_facility_id || '.');
      END IF;

      -- An analyst can only make changes within their assigned state
      IF l_user.role_code = 'ANALYST' AND l_user.state_code IS NOT NULL THEN
        IF l_state IS NULL AND p_facility_id IS NOT NULL THEN
          SELECT MAX(state_code) INTO l_state FROM facilities WHERE facility_id = p_facility_id;
        END IF;
        IF l_state IS NULL OR l_state <> l_user.state_code THEN
          log_denied(p_action, l_user.username || ' tried to act outside ' || l_user.state_code);
          err_pkg.raise_error(-20005, 'Out of scope: you are an analyst for ' || l_user.state_code ||
            ' only; this action concerns ' || NVL(l_state, 'all states') || '.');
        END IF;
      END IF;
    END IF;
  END require;

  -- Prevents database changes when nobody has logged in through the application
  PROCEDURE assert_session(p_table IN VARCHAR2) IS
  BEGIN
    IF NOT g_bulk_mode AND g_user_id IS NULL THEN
      err_pkg.raise_error(-20018, 'Direct changes to ' || p_table ||
        ' are not allowed. Log in with jw_app.login and use the JW_APP procedures.');
    END IF;
  END assert_session;
END sec_pkg;
/
