/* =====================================================================
   03_core_packages.sql     RUN AS: remit_app
   Building blocks used by every other package and trigger:
     err_pkg   : all custom exceptions + error codes in one place
     sec_pkg   : login, password hashing, role/active-account checks
     rules_pkg : reads the rule_settings table (limits & thresholds)
     audit_pkg : writes to the immutable audit_log
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

-- =====================================================================
-- err_pkg : custom exceptions with clear messages
-- =====================================================================
CREATE OR REPLACE PACKAGE err_pkg AS
  -- security
  e_inactive_account   EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive_account,   -20001);
  e_not_allowed        EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_allowed,        -20002);
  e_bad_login          EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_login,          -20003);
  -- business rules
  e_below_minimum      EXCEPTION; PRAGMA EXCEPTION_INIT(e_below_minimum,      -20010);  -- BR5
  e_needs_approval     EXCEPTION; PRAGMA EXCEPTION_INIT(e_needs_approval,     -20011);  -- BR2
  e_self_approval      EXCEPTION; PRAGMA EXCEPTION_INIT(e_self_approval,      -20012);  -- BR4
  e_sender_change      EXCEPTION; PRAGMA EXCEPTION_INIT(e_sender_change,      -20013);  -- BR4
  e_high_cost          EXCEPTION; PRAGMA EXCEPTION_INIT(e_high_cost,          -20014);  -- BR3
  e_audit_immutable    EXCEPTION; PRAGMA EXCEPTION_INIT(e_audit_immutable,    -20015);  -- BR6
  -- input / state problems
  e_not_found          EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_found,          -20020);
  e_invalid_input      EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_input,      -20021);
  e_corridor_closed    EXCEPTION; PRAGMA EXCEPTION_INIT(e_corridor_closed,    -20022);
  e_bad_state          EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_state,          -20023);
  e_no_fx_rate         EXCEPTION; PRAGMA EXCEPTION_INIT(e_no_fx_rate,         -20024);
  e_load_problem       EXCEPTION; PRAGMA EXCEPTION_INIT(e_load_problem,       -20030);

  -- Raise an error with a code from the list above and a clear message
  PROCEDURE raise_err(p_code IN PLS_INTEGER, p_msg IN VARCHAR2);
END err_pkg;
/

CREATE OR REPLACE PACKAGE BODY err_pkg AS
  PROCEDURE raise_err(p_code IN PLS_INTEGER, p_msg IN VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code, p_msg);
  END raise_err;
END err_pkg;
/

-- =====================================================================
-- sec_pkg : who is doing this, and are they allowed?
-- =====================================================================
CREATE OR REPLACE PACKAGE sec_pkg AS
  FUNCTION hash_password(p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2;

  -- Used by the website login page
  PROCEDURE login(p_username  IN  VARCHAR2,
                  p_password  IN  VARCHAR2,
                  o_user_id   OUT NUMBER,
                  o_role      OUT VARCHAR2,
                  o_full_name OUT VARCHAR2);

  -- Called at the start of EVERY action (website or SQL Developer).
  -- BR1: stops inactive / suspended accounts.
  -- Also stops a role doing an action it has no permission for.
  PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2);

  -- The person currently acting (used by triggers for the history)
  FUNCTION curr_user_id   RETURN NUMBER;
  FUNCTION curr_user_name RETURN VARCHAR2;
  FUNCTION curr_role      RETURN VARCHAR2;
  PROCEDURE clear_user;
END sec_pkg;
/

CREATE OR REPLACE PACKAGE BODY sec_pkg AS
  g_user_id   app_users.user_id%TYPE;
  g_username  app_users.username%TYPE;
  g_role      app_users.role_code%TYPE;

  FUNCTION hash_password(p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    v_hash VARCHAR2(64);
  BEGIN
    -- SHA-256 of "username:password" (the username works as a salt)
    SELECT RAWTOHEX(STANDARD_HASH(LOWER(p_username) || ':' || p_password, 'SHA256'))
      INTO v_hash FROM dual;
    RETURN v_hash;
  END hash_password;

  PROCEDURE login(p_username  IN  VARCHAR2,
                  p_password  IN  VARCHAR2,
                  o_user_id   OUT NUMBER,
                  o_role      OUT VARCHAR2,
                  o_full_name OUT VARCHAR2) IS
    v_hash    app_users.password_hash%TYPE;
    v_status  app_users.status%TYPE;
  BEGIN
    BEGIN
      SELECT user_id, role_code, full_name, password_hash, status
        INTO o_user_id, o_role, o_full_name, v_hash, v_status
        FROM app_users
       WHERE username = LOWER(TRIM(p_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20003, 'Login failed: wrong username or password.');
    END;

    IF v_hash <> hash_password(TRIM(p_username), p_password) THEN
      err_pkg.raise_err(-20003, 'Login failed: wrong username or password.');
    END IF;

    IF v_status <> 'ACTIVE' THEN
      err_pkg.raise_err(-20001, 'Account "' || LOWER(p_username) || '" is ' || v_status ||
                        '. Inactive or suspended accounts cannot use the system (Rule 1).');
    END IF;
  END login;

  PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    v_user    app_users%ROWTYPE;
    v_allowed NUMBER;
  BEGIN
    IF p_user_id IS NULL THEN
      err_pkg.raise_err(-20003, 'No user given. Every action must say which user is doing it.');
    END IF;

    BEGIN
      SELECT * INTO v_user FROM app_users WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20003, 'User id ' || p_user_id || ' does not exist.');
    END;

    -- Rule 1: Active Account Mandate
    IF v_user.status <> 'ACTIVE' THEN
      g_user_id := NULL; g_username := NULL; g_role := NULL;
      err_pkg.raise_err(-20001, 'Access denied: account "' || v_user.username || '" is ' ||
                        v_user.status || '. No query, quote or approval is allowed (Rule 1).');
    END IF;

    SELECT COUNT(*) INTO v_allowed
      FROM role_permissions
     WHERE role_code = v_user.role_code
       AND action_code = UPPER(p_action);

    IF v_allowed = 0 THEN
      err_pkg.raise_err(-20002, 'Access denied: role ' || v_user.role_code ||
                        ' is not allowed to do "' || UPPER(p_action) || '".');
    END IF;

    -- remember who is acting, for the triggers and the history
    g_user_id  := v_user.user_id;
    g_username := v_user.username;
    g_role     := v_user.role_code;
  END check_access;

  FUNCTION curr_user_id RETURN NUMBER IS
  BEGIN
    RETURN g_user_id;
  END;

  FUNCTION curr_user_name RETURN VARCHAR2 IS
  BEGIN
    -- If nobody logged in through the packages (e.g. a direct UPDATE in
    -- SQL Developer) we still record the database account.
    RETURN NVL(g_username, 'DB:' || SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END;

  FUNCTION curr_role RETURN VARCHAR2 IS
  BEGIN
    RETURN g_role;
  END;

  PROCEDURE clear_user IS
  BEGIN
    g_user_id := NULL; g_username := NULL; g_role := NULL;
  END;
END sec_pkg;
/

-- =====================================================================
-- rules_pkg : read limits and thresholds (admin can change them live)
-- =====================================================================
CREATE OR REPLACE PACKAGE rules_pkg AS
  FUNCTION get_value(p_key IN VARCHAR2) RETURN NUMBER;
END rules_pkg;
/

CREATE OR REPLACE PACKAGE BODY rules_pkg AS
  FUNCTION get_value(p_key IN VARCHAR2) RETURN NUMBER IS
    v_val rule_settings.num_value%TYPE;
  BEGIN
    SELECT num_value INTO v_val FROM rule_settings WHERE setting_key = UPPER(p_key);
    RETURN v_val;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      err_pkg.raise_err(-20020, 'Rule setting ' || UPPER(p_key) || ' is missing in rule_settings.');
  END get_value;
END rules_pkg;
/

-- =====================================================================
-- audit_pkg : one place that writes the history (Rule 6)
-- =====================================================================
CREATE OR REPLACE PACKAGE audit_pkg AS
  -- Writes one history line. If p_only_if_changed = TRUE and the old
  -- and new values are the same, nothing is written.
  PROCEDURE log_change(p_table     IN VARCHAR2,
                       p_key       IN VARCHAR2,
                       p_action    IN VARCHAR2,
                       p_column    IN VARCHAR2 DEFAULT NULL,
                       p_old       IN VARCHAR2 DEFAULT NULL,
                       p_new       IN VARCHAR2 DEFAULT NULL,
                       p_only_if_changed IN BOOLEAN DEFAULT TRUE);
END audit_pkg;
/

CREATE OR REPLACE PACKAGE BODY audit_pkg AS
  PROCEDURE log_change(p_table     IN VARCHAR2,
                       p_key       IN VARCHAR2,
                       p_action    IN VARCHAR2,
                       p_column    IN VARCHAR2 DEFAULT NULL,
                       p_old       IN VARCHAR2 DEFAULT NULL,
                       p_new       IN VARCHAR2 DEFAULT NULL,
                       p_only_if_changed IN BOOLEAN DEFAULT TRUE) IS
  BEGIN
    IF p_only_if_changed AND p_action = 'UPDATE'
       AND ((p_old = p_new) OR (p_old IS NULL AND p_new IS NULL)) THEN
      RETURN;   -- nothing really changed
    END IF;

    INSERT INTO audit_log (table_name, record_key, action, column_name,
                           old_value, new_value, changed_by_id, changed_by_name)
    VALUES (UPPER(p_table), p_key, p_action, UPPER(p_column),
            SUBSTR(p_old, 1, 400), SUBSTR(p_new, 1, 400),
            sec_pkg.curr_user_id, sec_pkg.curr_user_name);
  END log_change;
END audit_pkg;
/

PROMPT 03_core_packages.sql finished.
