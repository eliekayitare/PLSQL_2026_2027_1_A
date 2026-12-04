-- =====================================================================
-- ColdChain Watch - Phase 2/3: pkg_security  (Business Rule 1)
-- "Any user whose account is inactive is blocked from all actions; every
--  PL/SQL procedure verifies both user active status and role permission."
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
-- Every other package calls pkg_security.check_access FIRST.
-- Phase 3 addition: check_access also remembers WHO the application user is,
-- so the Phase 4 history triggers can write that user into AUDIT_LOG.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_security AS
  -- p_allowed_roles: one role or a comma list, e.g. 'ADMIN' or 'FARMER,TRANSPORTER'
  PROCEDURE check_access (p_user_id IN NUMBER, p_allowed_roles IN VARCHAR2);

  -- The application user who last passed check_access in this session (NULL if the check failed)
  FUNCTION current_user_id RETURN NUMBER;

  -- Phase 8 LOGIN: checks username + password (salted SHA-256 hash), then the active flag.
  -- Returns the user_id. Errors: -20004 wrong username or password, -20001 account inactive.
  FUNCTION login (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN NUMBER;

  -- Admin sets or resets a password (min 8 characters). Errors: -20005 too short, -20006 no such user.
  PROCEDURE set_password (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_new_password IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

  g_user_id NUMBER;     -- remembered for the audit triggers

  -- private helper: hash = SHA-256 of (salt + password), shown as 64 hex characters
  FUNCTION hash_pw (p_salt IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    v_hash VARCHAR2(64);
  BEGIN
    -- STANDARD_HASH is a SQL function, so it must run inside a SELECT
    SELECT RAWTOHEX(STANDARD_HASH(p_salt || p_password, 'SHA256')) INTO v_hash FROM dual;
    RETURN v_hash;
  END hash_pw;

  PROCEDURE check_access (p_user_id IN NUMBER, p_allowed_roles IN VARCHAR2) IS
    v_active app_users.is_active%TYPE;
    v_role   roles.role_name%TYPE;
  BEGIN
    g_user_id := NULL;               -- forget the previous user until this one passes

    SELECT u.is_active, r.role_name
    INTO   v_active, v_role
    FROM   app_users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.user_id = p_user_id;

    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;

    IF INSTR(',' || p_allowed_roles || ',', ',' || v_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' is not allowed to do this action.');
    END IF;

    g_user_id := p_user_id;          -- passed: remember who is acting
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
  END check_access;

  FUNCTION current_user_id RETURN NUMBER IS
  BEGIN
    RETURN g_user_id;
  END current_user_id;

  FUNCTION login (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN NUMBER IS
    v_user app_users%ROWTYPE;
  BEGIN
    g_user_id := NULL;
    SELECT * INTO v_user FROM app_users WHERE username = LOWER(TRIM(p_username));

    -- password is checked FIRST, so a stranger cannot learn which accounts are inactive
    IF v_user.pw_hash IS NULL OR v_user.pw_hash <> hash_pw(v_user.pw_salt, p_password) THEN
      RAISE_APPLICATION_ERROR(-20004, 'Invalid username or password.');
    END IF;

    IF v_user.is_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;

    RETURN v_user.user_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20004, 'Invalid username or password.');
  END login;

  PROCEDURE set_password (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_new_password IN VARCHAR2) IS
    v_salt app_users.pw_salt%TYPE := RAWTOHEX(SYS_GUID());
    v_rows PLS_INTEGER;
    v_hash app_users.pw_hash%TYPE;
  BEGIN
    check_access(p_admin_id, 'ADMIN');

    IF p_new_password IS NULL OR LENGTH(p_new_password) < 8 THEN
      RAISE_APPLICATION_ERROR(-20005, 'Password must have at least 8 characters.');
    END IF;

    v_hash := hash_pw(v_salt, p_new_password);   -- compute first (a package function cannot be called inside SQL)
    UPDATE app_users
    SET    pw_salt = v_salt, pw_hash = v_hash
    WHERE  user_id = p_user_id;
    v_rows := SQL%ROWCOUNT;
    IF v_rows = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'User ' || p_user_id || ' does not exist.');
    END IF;

    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (p_admin_id, 'SET_PASSWORD', 'APP_USERS', p_user_id, NULL, 'password changed');
    COMMIT;
  END set_password;

END pkg_security;
/
