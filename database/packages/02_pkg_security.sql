CREATE OR REPLACE PACKAGE BODY pkg_security AS

  FUNCTION hash_password(p_salt IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    l_hash RAW(32);
  BEGIN
    SELECT STANDARD_HASH(p_salt || p_password, 'SHA256')
      INTO l_hash
      FROM DUAL;
    RETURN LOWER(RAWTOHEX(l_hash));
  END;

  PROCEDURE record_failed_login(p_user_id IN NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_max NUMBER;
  BEGIN
    SELECT TO_NUMBER(setting_value) INTO l_max FROM system_settings WHERE setting_key = 'MAX_FAILED_LOGINS';
    UPDATE users_account
       SET failed_attempts = failed_attempts + 1,
           status = CASE WHEN failed_attempts + 1 >= l_max THEN 'LOCKED' ELSE status END
     WHERE user_id = p_user_id;
    COMMIT;
  END;

  PROCEDURE clear_session IS
  BEGIN
    g_user_id := NULL; g_username := NULL; g_role_code := NULL;
    g_org_id := NULL; g_country_id := NULL; g_system_job := NULL;
  END;

  PROCEDURE load_user(p_user_id IN NUMBER) IS
  BEGIN
    SELECT u.user_id, u.username, r.role_code, u.org_id, u.country_id
      INTO g_user_id, g_username, g_role_code, g_org_id, g_country_id
      FROM users_account u JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;
  END;

  PROCEDURE authenticate(p_username IN VARCHAR2, p_password IN VARCHAR2) IS
    l_user users_account%ROWTYPE;
  BEGIN
    clear_session;
    BEGIN
      SELECT * INTO l_user FROM users_account WHERE username = LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Authentication failed: invalid username or password.');
    END;
    IF l_user.status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_user.status || '. Contact the System Administrator.');
    END IF;
    IF hash_password(l_user.password_salt, p_password) <> l_user.password_hash THEN
      record_failed_login(l_user.user_id);
      RAISE_APPLICATION_ERROR(-20001, 'Authentication failed: invalid username or password.');
    END IF;
    UPDATE users_account SET failed_attempts = 0, last_login = SYSDATE WHERE user_id = l_user.user_id;
    load_user(l_user.user_id);
  END;

  PROCEDURE login_web(p_username IN VARCHAR2, p_password IN VARCHAR2,
                      p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2) IS
    l_minutes NUMBER;
    l_raw_token RAW(32);
  BEGIN
    authenticate(p_username, p_password);
    SELECT TO_NUMBER(setting_value) INTO l_minutes FROM system_settings WHERE setting_key = 'SESSION_MINUTES';
    SELECT STANDARD_HASH(RAWTOHEX(SYS_GUID()) || DBMS_RANDOM.STRING('X',32) || TO_CHAR(SYSTIMESTAMP,'FF9'), 'SHA256')
      INTO l_raw_token
      FROM DUAL;
    p_token := LOWER(RAWTOHEX(l_raw_token));
    INSERT INTO user_sessions (session_token, user_id, expires_on)
    VALUES (p_token, g_user_id, SYSDATE + l_minutes / 1440);
    SELECT full_name INTO p_full_name FROM users_account WHERE user_id = g_user_id;
    p_role := g_role_code;
    COMMIT;
  END;

  PROCEDURE resume_session(p_token IN VARCHAR2) IS
    l_user_id NUMBER; l_status VARCHAR2(10);
  BEGIN
    clear_session;
    BEGIN
      SELECT s.user_id, u.status INTO l_user_id, l_status
        FROM user_sessions s JOIN users_account u ON u.user_id = s.user_id
       WHERE s.session_token = p_token AND s.expires_on > SYSDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Session expired or invalid. Please log in again.');
    END;
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_status || '.');
    END IF;
    load_user(l_user_id);
  END;

  PROCEDURE logout(p_token IN VARCHAR2) IS
  BEGIN
    DELETE FROM user_sessions WHERE session_token = p_token;
    COMMIT;
    clear_session;
  END;

  PROCEDURE require_auth IS
  BEGIN
    IF g_system_job IS NOT NULL THEN RETURN; END IF;
    IF g_user_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'Not authenticated. Log in first.');
    END IF;
    DECLARE l_status VARCHAR2(10);
    BEGIN
      SELECT status INTO l_status FROM users_account WHERE user_id = g_user_id;
      IF l_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20002, 'Account is ' || l_status || '. Access blocked.');
      END IF;
    END;
  END;

  FUNCTION has_permission(p_code IN VARCHAR2) RETURN BOOLEAN IS
    l_cnt NUMBER;
  BEGIN
    IF g_system_job IS NOT NULL THEN RETURN TRUE; END IF;
    IF g_user_id IS NULL THEN RETURN FALSE; END IF;
    SELECT COUNT(*) INTO l_cnt
      FROM users_account u
      JOIN role_permissions rp ON rp.role_id = u.role_id
      JOIN permissions p ON p.permission_id = rp.permission_id
     WHERE u.user_id = g_user_id AND u.status = 'ACTIVE' AND p.permission_code = p_code;
    RETURN l_cnt > 0;
  END;

  FUNCTION perm_flag(p_code IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission(p_code) THEN 1 ELSE 0 END;
  END;

  PROCEDURE require_permission(p_code IN VARCHAR2) IS
  BEGIN
    require_auth;
    IF NOT has_permission(p_code) THEN
      RAISE_APPLICATION_ERROR(-20003, 'Permission denied: role ' || NVL(g_role_code,'?') ||
                              ' lacks permission ' || p_code || '.');
    END IF;
  END;

  FUNCTION in_scope_location(p_location_id IN NUMBER) RETURN NUMBER IS
    l_country NUMBER;
  BEGIN
    IF g_system_job IS NOT NULL OR g_role_code = 'SYS_ADMIN' THEN RETURN 1; END IF;
    IF g_user_id IS NULL THEN RETURN 0; END IF;
    IF g_country_id IS NULL THEN RETURN CASE WHEN g_role_code = 'DATA_ANALYST' THEN 1 ELSE 0 END; END IF;
    SELECT r.country_id INTO l_country
      FROM service_locations l JOIN regions r ON r.region_id = l.region_id
     WHERE l.location_id = p_location_id;
    RETURN CASE WHEN l_country = g_country_id THEN 1 ELSE 0 END;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 0;
  END;

  PROCEDURE require_scope(p_location_id IN NUMBER) IS
  BEGIN
    IF in_scope_location(p_location_id) = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: location ' || p_location_id ||
                              ' is outside your authorised country.');
    END IF;
  END;

  FUNCTION in_scope_country(p_country_id IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF g_system_job IS NOT NULL OR g_role_code = 'SYS_ADMIN' THEN RETURN 1; END IF;
    IF g_user_id IS NULL THEN RETURN 0; END IF;
    IF g_country_id IS NULL THEN RETURN CASE WHEN g_role_code = 'DATA_ANALYST' THEN 1 ELSE 0 END; END IF;
    RETURN CASE WHEN g_country_id = p_country_id THEN 1 ELSE 0 END;
  END;

  FUNCTION can_read_medical RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('HEALTH_READ') THEN 1 ELSE 0 END;
  END;
  FUNCTION can_read_social RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('SOCIAL_READ') THEN 1 ELSE 0 END;
  END;
  FUNCTION can_read_analytics RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN has_permission('ANALYTICS_READ') THEN 1 ELSE 0 END;
  END;

  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER) IS
    l_salt VARCHAR2(32); l_role NUMBER;
    l_raw_salt RAW(32);
  BEGIN
    require_permission('USER_MANAGE');
    IF LENGTH(p_password) < 8 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Password must have at least 8 characters.');
    END IF;
    BEGIN
      SELECT role_id INTO l_role FROM roles WHERE role_code = p_role_code;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown role ' || p_role_code);
    END;
    SELECT STANDARD_HASH(RAWTOHEX(SYS_GUID()) || DBMS_RANDOM.STRING('X',16), 'SHA256')
      INTO l_raw_salt
      FROM DUAL;
    l_salt := SUBSTR(LOWER(RAWTOHEX(l_raw_salt)), 1, 32);
    INSERT INTO users_account (username, full_name, password_salt, password_hash, role_id, org_id, country_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name, l_salt, hash_password(l_salt, p_password), l_role, p_org_id, p_country_id);
  END;

  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    require_permission('USER_MANAGE');
    UPDATE users_account
       SET status = p_status, failed_attempts = CASE WHEN p_status = 'ACTIVE' THEN 0 ELSE failed_attempts END
     WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'User not found: ' || p_username);
    END IF;
  END;

  PROCEDURE begin_system_job(p_job IN VARCHAR2) IS
  BEGIN
    g_system_job := p_job;
  END;
  PROCEDURE end_system_job IS
  BEGIN
    g_system_job := NULL;
  END;
END pkg_security;
/
