/* =====================================================================
   Kliniki360 - 05_kl_security.sql
   Users, roles and access (project rule 4).
   ---------------------------------------------------------------------
   * login() checks the password (salted SHA-256 hash) and returns a
     session token. The website keeps the token and passes it to every
     action.
   * require_role(token, roles) is called FIRST by every staff action in
     KL_APP. It stops the action with a clear message when the token is
     missing, unknown, logged out or expired, when the account is
     inactive, or when the role is not allowed. Because the check is in
     PL/SQL it applies the same way from the website and from SQL
     Developer.
   * Citizens never log in: their actions (search, report a problem)
     are public by design.

   TIME ZONES: the database server clock (UTC) can differ from the client
   session time zone. TIMESTAMP columns hold the server clock, so every
   comparison uses CAST(SYSTIMESTAMP AS TIMESTAMP) - the same clock with no
   time zone - instead of SYSTIMESTAMP, which Oracle would otherwise
   compare in the session's time zone.

   ERROR CODES used by Kliniki360
   ---------------------------------------------------------------------
   -20001 not logged in            -20011 bad location (rule 1)
   -20002 session expired          -20012 duplicate facility (rule 2)
   -20003 account inactive         -20013 type/owner not allowed (rule 3)
   -20004 role not allowed         -20014 manager: own facility only (rule 4)
   -20005 outside your country /   -20015 own request (rule 5)
          region (rule 10)         -20016 request not pending / reason needed
   -20006 wrong username/password  -20017 delete blocked (rule 6)
   -20007 account locked           -20018 too many reports (anti-spam)
   -20008 bad user data            -20019 invalid value
                                   -20020 record not found
   ===================================================================== */

SET DEFINE OFF

-- KL_CTX again, now with g_reason (read by the status-history trigger).
CREATE OR REPLACE PACKAGE kl_ctx AS
  g_app_user_id  NUMBER  := NULL;
  g_bulk_load    BOOLEAN := FALSE;
  g_reason       VARCHAR2(400 CHAR);

  PROCEDURE set_user (p_user_id NUMBER);
  FUNCTION  current_user_id RETURN NUMBER;
  FUNCTION  is_bulk_load    RETURN BOOLEAN;
END kl_ctx;
/

CREATE OR REPLACE PACKAGE BODY kl_ctx AS
  PROCEDURE set_user (p_user_id NUMBER) IS
  BEGIN
    g_app_user_id := p_user_id;
  END;

  FUNCTION current_user_id RETURN NUMBER IS
  BEGIN
    RETURN g_app_user_id;
  END;

  FUNCTION is_bulk_load RETURN BOOLEAN IS
  BEGIN
    RETURN g_bulk_load;
  END;
END kl_ctx;
/

CREATE OR REPLACE PACKAGE kl_security AS

  e_not_logged_in   EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_logged_in,   -20001);
  e_session_expired EXCEPTION; PRAGMA EXCEPTION_INIT(e_session_expired, -20002);
  e_inactive        EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive,        -20003);
  e_not_allowed     EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_allowed,     -20004);
  e_out_of_scope    EXCEPTION; PRAGMA EXCEPTION_INIT(e_out_of_scope,    -20005);
  e_bad_login       EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_login,       -20006);
  e_locked          EXCEPTION; PRAGMA EXCEPTION_INIT(e_locked,          -20007);
  e_bad_user_data   EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_user_data,   -20008);
  e_manager_own     EXCEPTION; PRAGMA EXCEPTION_INIT(e_manager_own,     -20014);
  e_not_found       EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_found,       -20020);

  -- salted SHA-256, as 64 hex characters
  FUNCTION hash_password (p_salt VARCHAR2, p_password VARCHAR2) RETURN VARCHAR2;

  -- returns a session token, or raises -20006 / -20007 / -20003
  FUNCTION  login  (p_username VARCHAR2, p_password VARCHAR2) RETURN VARCHAR2;
  PROCEDURE logout (p_token VARCHAR2);

  -- checks the token, active status and role; returns the user_id.
  -- p_roles is a comma list, e.g. 'HEALTH_OFFICER,ADMIN'.
  FUNCTION  require_role (p_token VARCHAR2, p_roles VARCHAR2) RETURN NUMBER;

  FUNCTION  role_of (p_user_id NUMBER) RETURN VARCHAR2;

  -- may this user act on facilities of this region? (raises -20005)
  PROCEDURE check_region_scope (p_user_id NUMBER, p_admin1_id NUMBER);

  -- may this user act on this facility? manager: own facility only (-20014),
  -- officer: inside scope (-20005), admin: always
  PROCEDURE check_facility_access (p_user_id NUMBER, p_facility_id NUMBER);

  -- first administrator, allowed only while no ADMIN exists
  PROCEDURE bootstrap_admin (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2);

  -- ADMIN only
  FUNCTION create_user (p_token       VARCHAR2,
                        p_username    VARCHAR2,
                        p_full_name   VARCHAR2,
                        p_password    VARCHAR2,
                        p_role_code   VARCHAR2,
                        p_email       VARCHAR2 DEFAULT NULL,
                        p_phone       VARCHAR2 DEFAULT NULL,
                        p_facility_id NUMBER   DEFAULT NULL,
                        p_country_id  NUMBER   DEFAULT NULL,
                        p_admin1_id   NUMBER   DEFAULT NULL) RETURN NUMBER;

  PROCEDURE set_user_active (p_token VARCHAR2, p_user_id NUMBER, p_active VARCHAR2);
  PROCEDURE add_scope       (p_token VARCHAR2, p_user_id NUMBER, p_country_id NUMBER,
                             p_admin1_id NUMBER DEFAULT NULL);
  -- new password for another user; also unlocks the account and ends its sessions
  PROCEDURE reset_password  (p_token VARCHAR2, p_user_id NUMBER, p_new_password VARCHAR2);
  -- removes the lock after too many wrong passwords
  PROCEDURE unlock_user     (p_token VARCHAR2, p_user_id NUMBER);

  -- any logged-in user
  PROCEDURE change_password (p_token VARCHAR2, p_old_password VARCHAR2, p_new_password VARCHAR2);
END kl_security;
/

CREATE OR REPLACE PACKAGE BODY kl_security AS

  /* ---------- helpers ---------- */
  FUNCTION friendly (p_code VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN LOWER(REPLACE(p_code, '_', ' '));
  END friendly;

  FUNCTION hash_password (p_salt VARCHAR2, p_password VARCHAR2) RETURN VARCHAR2 IS
    v_hash VARCHAR2(64);
  BEGIN
    SELECT LOWER(RAWTOHEX(STANDARD_HASH(p_salt || p_password, 'SHA256'))) INTO v_hash FROM dual;
    RETURN v_hash;
  END hash_password;

  FUNCTION new_salt RETURN VARCHAR2 IS
  BEGIN
    RETURN DBMS_RANDOM.STRING('X', 16);
  END new_salt;

  FUNCTION new_token RETURN VARCHAR2 IS
    v_token VARCHAR2(64);
  BEGIN
    SELECT LOWER(RAWTOHEX(STANDARD_HASH(RAWTOHEX(SYS_GUID()) || DBMS_RANDOM.STRING('X', 32)
                                        || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF9'), 'SHA256')))
    INTO v_token FROM dual;
    RETURN v_token;
  END new_token;

  PROCEDURE check_password_rules (p_password VARCHAR2) IS
  BEGIN
    IF p_password IS NULL OR LENGTH(p_password) < 8 THEN
      RAISE_APPLICATION_ERROR(-20008, 'The password must have at least 8 characters.');
    END IF;
  END check_password_rules;

  -- Kept even when the caller rolls back: a failed login must always be counted.
  PROCEDURE record_failed_login (p_user_id NUMBER, p_username VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_max  NUMBER := kl_util.setting('MAX_LOGIN_ATTEMPTS');
    v_lock NUMBER := kl_util.setting('LOCK_MINUTES');
  BEGIN
    IF p_user_id IS NOT NULL THEN
      UPDATE app_user
      SET    locked_until  = CASE WHEN failed_logins + 1 >= v_max
                                  THEN CAST(SYSTIMESTAMP AS TIMESTAMP) + NUMTODSINTERVAL(v_lock, 'MINUTE')
                                  ELSE locked_until END,
             failed_logins = CASE WHEN failed_logins + 1 >= v_max THEN 0 ELSE failed_logins + 1 END
      WHERE  user_id = p_user_id;
    END IF;
    INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
    VALUES ('APP_USER', NVL(TO_CHAR(p_user_id), 'unknown'), 'LOGIN_FAILED',
            'username=' || SUBSTR(p_username, 1, 40), p_user_id);
    COMMIT;
  END record_failed_login;

  /* ---------- login / logout ---------- */
  FUNCTION login (p_username VARCHAR2, p_password VARCHAR2) RETURN VARCHAR2 IS
    v_user  app_user%ROWTYPE;
    v_token VARCHAR2(64);
  BEGIN
    BEGIN
      SELECT * INTO v_user FROM app_user WHERE username = LOWER(TRIM(p_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        record_failed_login(NULL, p_username);
        RAISE_APPLICATION_ERROR(-20006, 'Wrong username or password.');
    END;

    IF v_user.locked_until IS NOT NULL AND v_user.locked_until > CAST(SYSTIMESTAMP AS TIMESTAMP) THEN
      RAISE_APPLICATION_ERROR(-20007, 'This account is locked after too many wrong passwords. '
        || 'Try again in ' || GREATEST(1, CEIL((CAST(v_user.locked_until AS DATE)
                                                - CAST(SYSTIMESTAMP AS DATE)) * 1440))
        || ' minute(s), or ask your administrator to unlock it.');
    END IF;

    IF hash_password(v_user.password_salt, p_password) <> v_user.password_hash THEN
      record_failed_login(v_user.user_id, p_username);
      RAISE_APPLICATION_ERROR(-20006, 'Wrong username or password.');
    END IF;

    IF v_user.is_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Your account is inactive. Contact your administrator.');
    END IF;

    kl_ctx.set_user(v_user.user_id);
    v_token := new_token;
    INSERT INTO user_session (session_token, user_id, expires_at)
    VALUES (v_token, v_user.user_id,
            CAST(SYSTIMESTAMP AS TIMESTAMP) + NUMTODSINTERVAL(kl_util.setting('SESSION_HOURS'), 'HOUR'));

    IF v_user.failed_logins <> 0 OR v_user.locked_until IS NOT NULL THEN
      UPDATE app_user SET failed_logins = 0, locked_until = NULL WHERE user_id = v_user.user_id;
    END IF;

    INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
    VALUES ('APP_USER', TO_CHAR(v_user.user_id), 'LOGIN', 'session started', v_user.user_id);
    COMMIT;
    RETURN v_token;
  END login;

  PROCEDURE logout (p_token VARCHAR2) IS
    v_user_id NUMBER;
  BEGIN
    UPDATE user_session SET ended_at = CAST(SYSTIMESTAMP AS TIMESTAMP)
    WHERE  session_token = p_token AND ended_at IS NULL
    RETURNING user_id INTO v_user_id;
    IF v_user_id IS NOT NULL THEN
      INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
      VALUES ('APP_USER', TO_CHAR(v_user_id), 'LOGOUT', 'session ended', v_user_id);
    END IF;
    kl_ctx.set_user(NULL);
    COMMIT;
  END logout;

  /* ---------- the check every staff action starts with ---------- */
  FUNCTION require_role (p_token VARCHAR2, p_roles VARCHAR2) RETURN NUMBER IS
    v_sess   user_session%ROWTYPE;
    v_active app_user.is_active%TYPE;
    v_role   app_role.role_code%TYPE;
  BEGIN
    kl_ctx.set_user(NULL);
    IF p_token IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'You must log in to do this action.');
    END IF;

    BEGIN
      SELECT * INTO v_sess FROM user_session WHERE session_token = p_token;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'You are not logged in (unknown session). Please log in again.');
    END;

    IF v_sess.ended_at IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'This session was logged out. Please log in again.');
    END IF;
    IF v_sess.expires_at < CAST(SYSTIMESTAMP AS TIMESTAMP) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Your session has expired. Please log in again.');
    END IF;

    SELECT u.is_active, r.role_code INTO v_active, v_role
    FROM   app_user u JOIN app_role r ON r.role_id = u.role_id
    WHERE  u.user_id = v_sess.user_id;

    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Your account is inactive, so you cannot do any action. Contact your administrator.');
    END IF;

    IF p_roles IS NOT NULL
       AND INSTR(',' || REPLACE(UPPER(p_roles), ' ', '') || ',', ',' || v_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20004,
        'Action not allowed: it needs the role ' || friendly(REPLACE(p_roles, ',', ' or '))
        || ', and you are a ' || friendly(v_role) || '.');
    END IF;

    kl_ctx.set_user(v_sess.user_id);
    RETURN v_sess.user_id;
  END require_role;

  FUNCTION role_of (p_user_id NUMBER) RETURN VARCHAR2 IS
    v_role app_role.role_code%TYPE;
  BEGIN
    SELECT r.role_code INTO v_role
    FROM   app_user u JOIN app_role r ON r.role_id = u.role_id
    WHERE  u.user_id = p_user_id;
    RETURN v_role;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'User ' || p_user_id || ' does not exist.');
  END role_of;

  /* ---------- scope checks ---------- */
  PROCEDURE check_region_scope (p_user_id NUMBER, p_admin1_id NUMBER) IS
    v_ok      NUMBER;
    v_country country.country_name%TYPE;
    v_region  admin1_region.admin1_name%TYPE;
  BEGIN
    IF role_of(p_user_id) = 'ADMIN' THEN RETURN; END IF;

    BEGIN
      SELECT c.country_name, a.admin1_name INTO v_country, v_region
      FROM   admin1_region a JOIN country c ON c.country_id = a.country_id
      WHERE  a.admin1_id = p_admin1_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Region ' || p_admin1_id || ' does not exist.');
    END;

    SELECT COUNT(*) INTO v_ok
    FROM   user_scope s JOIN admin1_region a ON a.country_id = s.country_id
    WHERE  s.user_id = p_user_id
    AND    a.admin1_id = p_admin1_id
    AND   (s.admin1_id IS NULL OR s.admin1_id = p_admin1_id);

    IF v_ok = 0 THEN
      RAISE_APPLICATION_ERROR(-20005, 'You can only act in your assigned country or region. '
        || v_region || ' (' || v_country || ') is outside your area.');
    END IF;
  END check_region_scope;

  PROCEDURE check_facility_access (p_user_id NUMBER, p_facility_id NUMBER) IS
    v_admin1   facility.admin1_id%TYPE;
    v_name     facility.facility_name%TYPE;
    v_own_fac  app_user.facility_id%TYPE;
    v_role     app_role.role_code%TYPE := role_of(p_user_id);
  BEGIN
    BEGIN
      SELECT admin1_id, facility_name INTO v_admin1, v_name
      FROM facility WHERE facility_id = p_facility_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Facility ' || p_facility_id || ' does not exist.');
    END;

    IF v_role = 'ADMIN' THEN
      RETURN;
    ELSIF v_role = 'FACILITY_MANAGER' THEN
      SELECT facility_id INTO v_own_fac FROM app_user WHERE user_id = p_user_id;
      IF v_own_fac IS NULL OR v_own_fac <> p_facility_id THEN
        RAISE_APPLICATION_ERROR(-20014,
          'As a facility manager you can only manage your own facility, not ' || v_name || '.');
      END IF;
    ELSE
      check_region_scope(p_user_id, v_admin1);
    END IF;
  END check_facility_access;

  /* ---------- user management ---------- */
  PROCEDURE bootstrap_admin (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2) IS
    v_count NUMBER;
    v_salt  VARCHAR2(32) := new_salt;
    v_role  NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   app_user u JOIN app_role r ON r.role_id = u.role_id
    WHERE  r.role_code = 'ADMIN';
    IF v_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20004,
        'An administrator already exists. New users must be created by an administrator.');
    END IF;
    check_password_rules(p_password);

    SELECT role_id INTO v_role FROM app_role WHERE role_code = 'ADMIN';
    INSERT INTO app_user (username, full_name, password_hash, password_salt, role_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name, hash_password(v_salt, p_password), v_salt, v_role);
    COMMIT;
  END bootstrap_admin;

  FUNCTION create_user (p_token       VARCHAR2,
                        p_username    VARCHAR2,
                        p_full_name   VARCHAR2,
                        p_password    VARCHAR2,
                        p_role_code   VARCHAR2,
                        p_email       VARCHAR2 DEFAULT NULL,
                        p_phone       VARCHAR2 DEFAULT NULL,
                        p_facility_id NUMBER   DEFAULT NULL,
                        p_country_id  NUMBER   DEFAULT NULL,
                        p_admin1_id   NUMBER   DEFAULT NULL) RETURN NUMBER IS
    v_admin    NUMBER := require_role(p_token, 'ADMIN');
    v_role_id  NUMBER;
    v_user_id  NUMBER;
    v_salt     VARCHAR2(32) := new_salt;
    v_username VARCHAR2(40 CHAR) := LOWER(TRIM(p_username));
    v_fac_admin1  NUMBER;
    v_fac_country NUMBER;
    v_check    NUMBER;
  BEGIN
    IF v_username IS NULL OR NOT REGEXP_LIKE(v_username, '^[a-z0-9._]{3,40}$') THEN
      RAISE_APPLICATION_ERROR(-20008,
        'The username must be 3 to 40 characters: lowercase letters, digits, dot or underscore.');
    END IF;
    IF TRIM(p_full_name) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008, 'The full name is required.');
    END IF;
    check_password_rules(p_password);

    BEGIN
      SELECT role_id INTO v_role_id FROM app_role WHERE role_code = UPPER(p_role_code);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20008, 'Unknown role "' || p_role_code
          || '". Use FACILITY_MANAGER, HEALTH_OFFICER or ADMIN.');
    END;

    IF UPPER(p_role_code) = 'FACILITY_MANAGER' THEN
      IF p_facility_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20008, 'A facility manager must be linked to a facility.');
      END IF;
      BEGIN
        SELECT f.admin1_id, a.country_id INTO v_fac_admin1, v_fac_country
        FROM facility f JOIN admin1_region a ON a.admin1_id = f.admin1_id
        WHERE f.facility_id = p_facility_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20020, 'Facility ' || p_facility_id || ' does not exist.');
      END;
    ELSIF UPPER(p_role_code) = 'HEALTH_OFFICER' THEN
      IF p_country_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20008, 'A health officer must be assigned to a country.');
      END IF;
      IF p_admin1_id IS NOT NULL THEN
        SELECT COUNT(*) INTO v_check FROM admin1_region
        WHERE admin1_id = p_admin1_id AND country_id = p_country_id;
        IF v_check = 0 THEN
          RAISE_APPLICATION_ERROR(-20008, 'Region ' || p_admin1_id || ' is not in country ' || p_country_id || '.');
        END IF;
      END IF;
    END IF;

    BEGIN
      INSERT INTO app_user (username, full_name, email, phone_number, password_hash, password_salt,
                            role_id, facility_id)
      VALUES (v_username, TRIM(p_full_name), p_email, p_phone, hash_password(v_salt, p_password), v_salt,
              v_role_id, CASE WHEN UPPER(p_role_code) = 'FACILITY_MANAGER' THEN p_facility_id END)
      RETURNING user_id INTO v_user_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20008, 'This username or phone number is already used by another account.');
    END;

    IF UPPER(p_role_code) = 'FACILITY_MANAGER' THEN
      INSERT INTO user_scope (user_id, country_id, admin1_id) VALUES (v_user_id, v_fac_country, v_fac_admin1);
    ELSIF UPPER(p_role_code) = 'HEALTH_OFFICER' THEN
      INSERT INTO user_scope (user_id, country_id, admin1_id) VALUES (v_user_id, p_country_id, p_admin1_id);
    END IF;

    COMMIT;
    RETURN v_user_id;
  END create_user;

  PROCEDURE set_user_active (p_token VARCHAR2, p_user_id NUMBER, p_active VARCHAR2) IS
    v_admin NUMBER := require_role(p_token, 'ADMIN');
  BEGIN
    IF UPPER(p_active) NOT IN ('Y', 'N') THEN
      RAISE_APPLICATION_ERROR(-20019, 'Active must be Y or N.');
    END IF;
    IF p_user_id = v_admin THEN
      RAISE_APPLICATION_ERROR(-20004, 'You cannot change the active status of your own account.');
    END IF;

    UPDATE app_user SET is_active = UPPER(p_active) WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'User ' || p_user_id || ' does not exist.');
    END IF;

    -- an inactive user is logged out everywhere at once
    IF UPPER(p_active) = 'N' THEN
      UPDATE user_session SET ended_at = CAST(SYSTIMESTAMP AS TIMESTAMP) WHERE user_id = p_user_id AND ended_at IS NULL;
    END IF;
    COMMIT;
  END set_user_active;

  PROCEDURE add_scope (p_token VARCHAR2, p_user_id NUMBER, p_country_id NUMBER,
                       p_admin1_id NUMBER DEFAULT NULL) IS
    v_admin NUMBER := require_role(p_token, 'ADMIN');
  BEGIN
    IF role_of(p_user_id) <> 'HEALTH_OFFICER' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Extra areas can only be given to health officers.');
    END IF;
    INSERT INTO user_scope (user_id, country_id, admin1_id) VALUES (p_user_id, p_country_id, p_admin1_id);
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(-20008, 'This user already has that area.');
  END add_scope;

  PROCEDURE reset_password (p_token VARCHAR2, p_user_id NUMBER, p_new_password VARCHAR2) IS
    v_admin NUMBER := require_role(p_token, 'ADMIN');
    v_salt  VARCHAR2(32) := new_salt;
  BEGIN
    IF p_user_id = v_admin THEN
      RAISE_APPLICATION_ERROR(-20004, 'Use "Change my password" for your own account.');
    END IF;
    check_password_rules(p_new_password);

    UPDATE app_user
    SET    password_salt = v_salt,
           password_hash = hash_password(v_salt, p_new_password),
           failed_logins = 0,
           locked_until  = NULL
    WHERE  user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'User ' || p_user_id || ' does not exist.');
    END IF;

    -- the old password must not keep working through an open session
    UPDATE user_session SET ended_at = CAST(SYSTIMESTAMP AS TIMESTAMP)
    WHERE  user_id = p_user_id AND ended_at IS NULL;
    COMMIT;
  END reset_password;

  PROCEDURE unlock_user (p_token VARCHAR2, p_user_id NUMBER) IS
    v_admin NUMBER := require_role(p_token, 'ADMIN');
  BEGIN
    UPDATE app_user SET failed_logins = 0, locked_until = NULL WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'User ' || p_user_id || ' does not exist.');
    END IF;
    COMMIT;
  END unlock_user;

  PROCEDURE change_password (p_token VARCHAR2, p_old_password VARCHAR2, p_new_password VARCHAR2) IS
    v_user_id NUMBER := require_role(p_token, NULL);
    v_user    app_user%ROWTYPE;
    v_salt    VARCHAR2(32) := new_salt;
  BEGIN
    SELECT * INTO v_user FROM app_user WHERE user_id = v_user_id;
    IF hash_password(v_user.password_salt, p_old_password) <> v_user.password_hash THEN
      RAISE_APPLICATION_ERROR(-20006, 'Your current password is wrong.');
    END IF;
    check_password_rules(p_new_password);
    UPDATE app_user SET password_salt = v_salt, password_hash = hash_password(v_salt, p_new_password)
    WHERE user_id = v_user_id;
    COMMIT;
  END change_password;

END kl_security;
/

SHOW ERRORS PACKAGE BODY kl_security
