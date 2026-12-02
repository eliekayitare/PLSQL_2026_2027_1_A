-- =====================================================================
-- ColdChain Watch - Phase 3, Part F: pkg_admin  (administration)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
-- Only an ACTIVE ADMIN can use these procedures (Rule 1).
-- Changes to users and limits are written to AUDIT_LOG by triggers in Phase 4 (Rule 6).
--
-- Error codes
--   -20060 username and full name are required   -20061 username already used
--   -20062 unknown role                          -20063 unknown district
--   -20064 user not found                        -20065 you cannot deactivate yourself
--   -20066 active flag must be Y or N            -20067 limit must be between -5 and 40 C
--   -20068 a farmer needs a district             (unknown produce: -20020)
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_admin AS
  -- Create a new user (starts ACTIVE). Handlers also get a compliance score row.
  PROCEDURE create_user (p_admin_id       IN NUMBER,
                         p_username       IN VARCHAR2,
                         p_full_name      IN VARCHAR2,
                         p_role_name      IN VARCHAR2,         -- FARMER, TRANSPORTER, MARKET_AGENT or ADMIN
                         p_district_name  IN VARCHAR2 DEFAULT NULL);

  -- Activate ('Y') or deactivate ('N') an account
  PROCEDURE set_user_active (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_active IN VARCHAR2);

  -- Change the maximum temperature for a produce (affects readings recorded from now on)
  PROCEDURE set_limit (p_admin_id IN NUMBER, p_produce_name IN VARCHAR2, p_new_limit IN NUMBER);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  PROCEDURE create_user (p_admin_id       IN NUMBER,
                         p_username       IN VARCHAR2,
                         p_full_name      IN VARCHAR2,
                         p_role_name      IN VARCHAR2,
                         p_district_name  IN VARCHAR2 DEFAULT NULL) IS
    v_username  app_users.username%TYPE := LOWER(TRIM(p_username));
    v_role_id   roles.role_id%TYPE;
    v_role      roles.role_name%TYPE    := UPPER(TRIM(p_role_name));
    v_district  districts.district_id%TYPE;
    v_count     PLS_INTEGER;
    v_new_id    app_users.user_id%TYPE;
  BEGIN
    pkg_security.check_access(p_admin_id, 'ADMIN');

    IF v_username IS NULL OR TRIM(p_full_name) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20060, 'Username and full name are required.');
    END IF;

    SELECT COUNT(*) INTO v_count FROM app_users WHERE username = v_username;
    IF v_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20061, 'Username "' || v_username || '" is already used.');
    END IF;

    BEGIN
      SELECT role_id INTO v_role_id FROM roles WHERE role_name = v_role;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20062, 'Unknown role "' || p_role_name ||
                                '". Use FARMER, TRANSPORTER, MARKET_AGENT or ADMIN.');
    END;

    IF p_district_name IS NOT NULL THEN
      BEGIN
        SELECT district_id INTO v_district FROM districts
        WHERE  UPPER(district_name) = UPPER(TRIM(p_district_name));
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20063, 'Unknown district "' || p_district_name || '".');
      END;
    ELSIF v_role = 'FARMER' THEN
      RAISE_APPLICATION_ERROR(-20068, 'A farmer needs a district.');
    END IF;

    INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
    VALUES (v_username, TRIM(p_full_name), v_role_id, v_district, 'Y')
    RETURNING user_id INTO v_new_id;

    IF v_role <> 'ADMIN' THEN
      INSERT INTO handler_compliance (user_id) VALUES (v_new_id);
    END IF;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || v_new_id || ' (' || v_username || ') created as ' || v_role || '. Account is active.');
  END create_user;

  PROCEDURE set_user_active (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_active IN VARCHAR2) IS
    v_flag     CHAR(1) := UPPER(TRIM(p_active));
    v_username app_users.username%TYPE;
  BEGIN
    pkg_security.check_access(p_admin_id, 'ADMIN');

    IF v_flag IS NULL OR v_flag NOT IN ('Y', 'N') THEN
      RAISE_APPLICATION_ERROR(-20066, 'Active flag must be Y or N.');
    END IF;

    IF p_user_id = p_admin_id AND v_flag = 'N' THEN
      RAISE_APPLICATION_ERROR(-20065, 'You cannot deactivate your own account.');
    END IF;

    BEGIN
      SELECT username INTO v_username FROM app_users WHERE user_id = p_user_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20064, 'User ' || p_user_id || ' does not exist.');
    END;

    UPDATE app_users SET is_active = v_flag WHERE user_id = p_user_id;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || v_username || ' is now ' || CASE v_flag WHEN 'Y' THEN 'ACTIVE' ELSE 'INACTIVE' END || '.');
  END set_user_active;

  PROCEDURE set_limit (p_admin_id IN NUMBER, p_produce_name IN VARCHAR2, p_new_limit IN NUMBER) IS
    v_old produce_types.max_temp_c%TYPE;
    v_name VARCHAR2(20) := UPPER(TRIM(p_produce_name));
  BEGIN
    pkg_security.check_access(p_admin_id, 'ADMIN');

    IF p_new_limit IS NULL OR p_new_limit < -5 OR p_new_limit > 40 THEN
      RAISE_APPLICATION_ERROR(-20067, 'Limit must be a number between -5 and 40 C.');
    END IF;

    BEGIN
      SELECT max_temp_c INTO v_old FROM produce_types WHERE produce_name = v_name FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Unknown produce type "' || p_produce_name || '". Use MILK, FISH or TOMATOES.');
    END;

    UPDATE produce_types SET max_temp_c = p_new_limit, updated_at = SYSDATE WHERE produce_name = v_name;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Limit for ' || v_name || ' changed from ' || v_old || ' C to ' || p_new_limit || ' C.');
  END set_limit;

END pkg_admin;
/
