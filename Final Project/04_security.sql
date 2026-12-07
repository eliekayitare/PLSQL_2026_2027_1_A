-- ===========================================================
-- 04_security.sql 
-- Custom exceptions, login/role/active checks, demo users, admin actions.
-- HOW ACCESS WORKS
--   Every action procedure takes the acting username as its first parameter and
--   calls pkg_security.require_role(...). It checks, in this order:
--     1. the user exists          -> ORA-20201
--     2. the account is ACTIVE    -> ORA-20202  (inactive users can do nothing)
--     3. the role is allowed      -> ORA-20203
--   This is inside Oracle, so it applies from the website AND from SQL Developer.
-- ===========================================================

-- ---------- 1. Custom exceptions ----------
CREATE OR REPLACE PACKAGE pkg_errors AS
  c_user_not_found   CONSTANT PLS_INTEGER := -20201;
  c_user_inactive    CONSTANT PLS_INTEGER := -20202;
  c_not_authorized   CONSTANT PLS_INTEGER := -20203;
  c_market_denied    CONSTANT PLS_INTEGER := -20204;
  c_bad_login        CONSTANT PLS_INTEGER := -20205;
  c_invalid_value    CONSTANT PLS_INTEGER := -20211;
  c_future_date      CONSTANT PLS_INTEGER := -20212;
  c_duplicate        CONSTANT PLS_INTEGER := -20213;
  c_unknown_ref      CONSTANT PLS_INTEGER := -20214;
  c_reason_required  CONSTANT PLS_INTEGER := -20215;
  c_invalid_state    CONSTANT PLS_INTEGER := -20216;
  c_self_approval    CONSTANT PLS_INTEGER := -20217;
  c_direct_change    CONSTANT PLS_INTEGER := -20218;

  e_user_not_found   EXCEPTION; PRAGMA EXCEPTION_INIT(e_user_not_found,  -20201);
  e_user_inactive    EXCEPTION; PRAGMA EXCEPTION_INIT(e_user_inactive,   -20202);
  e_not_authorized   EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_authorized,  -20203);
  e_market_denied    EXCEPTION; PRAGMA EXCEPTION_INIT(e_market_denied,   -20204);
  e_bad_login        EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_login,       -20205);
  e_invalid_value    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_value,   -20211);
  e_future_date      EXCEPTION; PRAGMA EXCEPTION_INIT(e_future_date,     -20212);
  e_duplicate        EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate,       -20213);
  e_unknown_ref      EXCEPTION; PRAGMA EXCEPTION_INIT(e_unknown_ref,     -20214);
  e_reason_required  EXCEPTION; PRAGMA EXCEPTION_INIT(e_reason_required, -20215);
  e_invalid_state    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_state,   -20216);
  e_self_approval    EXCEPTION; PRAGMA EXCEPTION_INIT(e_self_approval,   -20217);
  e_direct_change    EXCEPTION; PRAGMA EXCEPTION_INIT(e_direct_change,   -20218);
END pkg_errors;
/

-- ---------- 2. Security package ----------
CREATE OR REPLACE PACKAGE pkg_security AS
  FUNCTION  hash_password (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION  authenticate  (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2;  -- returns role name
  FUNCTION  get_user      (p_username IN VARCHAR2) RETURN app_user%ROWTYPE;
  FUNCTION  require_active (p_username IN VARCHAR2) RETURN app_user%ROWTYPE;
  FUNCTION  require_role  (p_username IN VARCHAR2,
                           p_allowed  IN VARCHAR2,      -- comma list, e.g. 'ADMIN,ANALYST'
                           p_action   IN VARCHAR2) RETURN app_user%ROWTYPE;
  PROCEDURE require_market_access (p_user_id IN NUMBER, p_market_id IN NUMBER);
  FUNCTION  role_of (p_user_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION  current_actor RETURN VARCHAR2;               -- used by audit triggers
  PROCEDURE log_action (p_table IN VARCHAR2, p_key IN VARCHAR2, p_action IN VARCHAR2,
                        p_old IN VARCHAR2, p_new IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_actor VARCHAR2(40);

  FUNCTION hash_password (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    l_hash VARCHAR2(128);
  BEGIN
    SELECT RAWTOHEX(STANDARD_HASH(LOWER(TRIM(p_username)) || ':' || p_password, 'SHA256'))
    INTO   l_hash FROM dual;
    RETURN l_hash;
  END hash_password;

  FUNCTION get_user (p_username IN VARCHAR2) RETURN app_user%ROWTYPE IS
    l_user app_user%ROWTYPE;
  BEGIN
    SELECT * INTO l_user FROM app_user WHERE username = LOWER(TRIM(p_username));
    RETURN l_user;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_user_not_found,
        'User "' || p_username || '" does not exist.');
  END get_user;

  FUNCTION require_active (p_username IN VARCHAR2) RETURN app_user%ROWTYPE IS
    l_user app_user%ROWTYPE;
  BEGIN
    l_user := get_user(p_username);
    IF l_user.status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_user_inactive,
        'Account "' || l_user.username || '" is inactive. No action is allowed.');
    END IF;
    g_actor := l_user.username;          -- so audit triggers record the app user
    RETURN l_user;
  END require_active;

  FUNCTION role_of (p_user_id IN NUMBER) RETURN VARCHAR2 IS
    l_role VARCHAR2(30);
  BEGIN
    SELECT r.role_name INTO l_role
    FROM   app_user u JOIN app_role r ON r.role_id = u.role_id
    WHERE  u.user_id = p_user_id;
    RETURN l_role;
  END role_of;

  FUNCTION require_role (p_username IN VARCHAR2, p_allowed IN VARCHAR2,
                         p_action   IN VARCHAR2) RETURN app_user%ROWTYPE IS
    l_user app_user%ROWTYPE;
    l_role VARCHAR2(30);
  BEGIN
    l_user := require_active(p_username);
    l_role := role_of(l_user.user_id);
    IF INSTR(',' || p_allowed || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_not_authorized,
        'Role ' || l_role || ' is not allowed to ' || p_action ||
        '. Allowed role(s): ' || p_allowed || '.');
    END IF;
    RETURN l_user;
  END require_role;

  PROCEDURE require_market_access (p_user_id IN NUMBER, p_market_id IN NUMBER) IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM officer_market
    WHERE  user_id = p_user_id AND market_id = p_market_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_market_denied,
        'You are not assigned to market ' || p_market_id ||
        '. Market officers can only work on their assigned markets.');
    END IF;
  END require_market_access;

  -- Login check for the website. Never says which part was wrong.
  FUNCTION authenticate (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    l_user app_user%ROWTYPE;
  BEGIN
    BEGIN
      l_user := get_user(p_username);
    EXCEPTION
      WHEN pkg_errors.e_user_not_found THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_login, 'Wrong username or password.');
    END;
    IF l_user.status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_user_inactive,
        'Account "' || l_user.username || '" is inactive. No action is allowed.');
    END IF;
    IF l_user.password_hash <> hash_password(p_username, p_password) THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_login, 'Wrong username or password.');
    END IF;
    g_actor := l_user.username;
    RETURN role_of(l_user.user_id);
  END authenticate;

  FUNCTION current_actor RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_actor, SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END current_actor;

  -- Writes a history row (used for decisions; triggers log the data changes)
  PROCEDURE log_action (p_table IN VARCHAR2, p_key IN VARCHAR2, p_action IN VARCHAR2,
                        p_old IN VARCHAR2, p_new IN VARCHAR2) IS
  BEGIN
    INSERT INTO audit_log (table_name, record_key, action_type, old_value, new_value, done_by)
    VALUES (p_table, p_key, p_action, SUBSTR(p_old, 1, 1000), SUBSTR(p_new, 1, 1000), current_actor);
  END log_action;
END pkg_security;
/

-- ---------- 3. Admin actions (rule: only Admin manages users and settings) ----------
CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE create_user (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                         p_password IN VARCHAR2, p_role_name IN VARCHAR2);
  PROCEDURE set_user_status (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_status IN VARCHAR2);
  PROCEDURE assign_market (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_market_id IN NUMBER);
  PROCEDURE set_setting (p_actor IN VARCHAR2, p_key IN VARCHAR2, p_value IN NUMBER);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  PROCEDURE create_user (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                         p_password IN VARCHAR2, p_role_name IN VARCHAR2) IS
    l_admin   app_user%ROWTYPE;
    l_role_id NUMBER;
    l_name    VARCHAR2(40) := LOWER(TRIM(p_username));
  BEGIN
    l_admin := pkg_security.require_role(p_actor, 'ADMIN', 'create users');
    IF l_name IS NULL OR LENGTH(p_password) < 8 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value,
        'Username is required and the password must have at least 8 characters.');
    END IF;
    BEGIN
      SELECT role_id INTO l_role_id FROM app_role WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref,
          'Unknown role "' || p_role_name || '". Use ADMIN, ANALYST, MARKET_OFFICER or CITIZEN.');
    END;
    BEGIN
      INSERT INTO app_user (username, full_name, password_hash, role_id)
      VALUES (l_name, p_full_name, pkg_security.hash_password(l_name, p_password), l_role_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_duplicate, 'Username "' || l_name || '" already exists.');
    END;
    pkg_security.log_action('APP_USER', l_name, 'INSERT', NULL,
                            'role=' || UPPER(TRIM(p_role_name)) || ', created by ' || l_admin.username);
    COMMIT;
  END create_user;

  PROCEDURE set_user_status (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_status IN VARCHAR2) IS
    l_admin app_user%ROWTYPE;
    l_user  app_user%ROWTYPE;
  BEGIN
    l_admin := pkg_security.require_role(p_actor, 'ADMIN', 'change account status');
    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Status must be ACTIVE or INACTIVE.');
    END IF;
    l_user := pkg_security.get_user(p_username);
    IF l_user.user_id = l_admin.user_id AND UPPER(p_status) = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state, 'An admin cannot deactivate their own account.');
    END IF;
    UPDATE app_user SET status = UPPER(p_status) WHERE user_id = l_user.user_id;
    pkg_security.log_action('APP_USER', l_user.username, 'UPDATE',
                            'status=' || l_user.status, 'status=' || UPPER(p_status));
    COMMIT;
  END set_user_status;

  PROCEDURE assign_market (p_actor IN VARCHAR2, p_username IN VARCHAR2, p_market_id IN NUMBER) IS
    l_admin app_user%ROWTYPE;
    l_user  app_user%ROWTYPE;
    l_n     NUMBER;
  BEGIN
    l_admin := pkg_security.require_role(p_actor, 'ADMIN', 'assign markets');
    l_user  := pkg_security.get_user(p_username);
    IF pkg_security.role_of(l_user.user_id) <> 'MARKET_OFFICER' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state, 'Only MARKET_OFFICER users can be assigned markets.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM market WHERE market_id = p_market_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Market ' || p_market_id || ' does not exist.');
    END IF;
    BEGIN
      INSERT INTO officer_market (user_id, market_id) VALUES (l_user.user_id, p_market_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_duplicate, 'This market is already assigned to this officer.');
    END;
    pkg_security.log_action('OFFICER_MARKET', l_user.username || '/' || p_market_id, 'INSERT', NULL, 'assigned');
    COMMIT;
  END assign_market;

  PROCEDURE set_setting (p_actor IN VARCHAR2, p_key IN VARCHAR2, p_value IN NUMBER) IS
    l_admin app_user%ROWTYPE;
    l_old   NUMBER;
  BEGIN
    l_admin := pkg_security.require_role(p_actor, 'ADMIN', 'change system settings');
    IF p_value IS NULL OR p_value <= 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Setting value must be greater than 0.');
    END IF;
    BEGIN
      SELECT setting_value INTO l_old FROM system_setting WHERE setting_key = UPPER(p_key);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Unknown setting "' || p_key || '".');
    END;
    UPDATE system_setting SET setting_value = p_value WHERE setting_key = UPPER(p_key);
    pkg_security.log_action('SYSTEM_SETTING', UPPER(p_key), 'UPDATE', TO_CHAR(l_old), TO_CHAR(p_value));
    COMMIT;
  END set_setting;
END pkg_admin;
/

-- ---------- 4. Demo users (DEMO PASSWORDS: change before any real use) ----------
-- Hash format must match pkg_security.hash_password: SHA256 of lower(username):password
INSERT INTO app_user (username, full_name, password_hash, role_id, status)
SELECT 'admin', 'System Admin', RAWTOHEX(STANDARD_HASH('admin:Admin#2026', 'SHA256')), role_id, 'ACTIVE'
FROM app_role WHERE role_name = 'ADMIN'
AND NOT EXISTS (SELECT 1 FROM app_user WHERE username = 'admin');

INSERT INTO app_user (username, full_name, password_hash, role_id, status)
SELECT 'analyst1', 'Demo Analyst', RAWTOHEX(STANDARD_HASH('analyst1:Analyst#2026', 'SHA256')), role_id, 'ACTIVE'
FROM app_role WHERE role_name = 'ANALYST'
AND NOT EXISTS (SELECT 1 FROM app_user WHERE username = 'analyst1');

INSERT INTO app_user (username, full_name, password_hash, role_id, status)
SELECT 'officer1', 'Demo Market Officer', RAWTOHEX(STANDARD_HASH('officer1:Officer#2026', 'SHA256')), role_id, 'ACTIVE'
FROM app_role WHERE role_name = 'MARKET_OFFICER'
AND NOT EXISTS (SELECT 1 FROM app_user WHERE username = 'officer1');

INSERT INTO app_user (username, full_name, password_hash, role_id, status)
SELECT 'citizen1', 'Demo Citizen', RAWTOHEX(STANDARD_HASH('citizen1:Citizen#2026', 'SHA256')), role_id, 'ACTIVE'
FROM app_role WHERE role_name = 'CITIZEN'
AND NOT EXISTS (SELECT 1 FROM app_user WHERE username = 'citizen1');

INSERT INTO app_user (username, full_name, password_hash, role_id, status)
SELECT 'closed1', 'Demo Inactive Officer', RAWTOHEX(STANDARD_HASH('closed1:Closed#2026', 'SHA256')), role_id, 'INACTIVE'
FROM app_role WHERE role_name = 'MARKET_OFFICER'
AND NOT EXISTS (SELECT 1 FROM app_user WHERE username = 'closed1');

-- officer1 works in two Kigali markets (ids 1076 Kigali, 1091 Nyabugogo come from the WFP file)
INSERT INTO officer_market (user_id, market_id)
SELECT u.user_id, m.market_id FROM app_user u, market m
WHERE u.username = 'officer1' AND m.market_id IN (1076, 1091)
AND NOT EXISTS (SELECT 1 FROM officer_market o WHERE o.user_id = u.user_id AND o.market_id = m.market_id);
COMMIT;

SHOW ERRORS