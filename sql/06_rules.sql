-- Creates pkg_rules: the fixed limits, the error number for each business rule, and the role check that every procedure runs first.

CREATE OR REPLACE PACKAGE pkg_rules IS

  c_first_year        CONSTANT PLS_INTEGER := 1961;
  c_last_year         CONSTANT PLS_INTEGER := 2100;
  c_yield_jump_ratio  CONSTANT NUMBER      := 3;
  c_min_note_length   CONSTANT PLS_INTEGER := 10;
  c_min_threshold_pct CONSTANT NUMBER      := 1;
  c_max_threshold_pct CONSTANT NUMBER      := 100;

  c_err_rule1     CONSTANT PLS_INTEGER := -20001;
  c_err_rule3     CONSTANT PLS_INTEGER := -20003;
  c_err_rule4     CONSTANT PLS_INTEGER := -20004;
  c_err_rule5     CONSTANT PLS_INTEGER := -20005;
  c_err_rule6     CONSTANT PLS_INTEGER := -20006;
  c_err_rule7     CONSTANT PLS_INTEGER := -20007;
  c_err_inactive  CONSTANT PLS_INTEGER := -20009;
  c_err_no_access CONSTANT PLS_INTEGER := -20010;
  c_err_not_found CONSTANT PLS_INTEGER := -20013;
  c_err_duplicate CONSTANT PLS_INTEGER := -20014;
  c_err_bad_input CONSTANT PLS_INTEGER := -20015;

  g_user_id users.user_id%TYPE;

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);

  FUNCTION can_do (p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION current_user_id RETURN NUMBER;

END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules IS

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    v_status  users.status%TYPE;
    v_role    roles.role_name%TYPE;
    v_allowed PLS_INTEGER;
    v_denied  VARCHAR2(100);
  BEGIN
    BEGIN
      SELECT u.status, r.role_name INTO v_status, v_role
      FROM   users u
      JOIN   roles r ON r.role_id = u.role_id
      WHERE  u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(c_err_inactive, 'User ' || p_user_id || ' does not exist');
    END;

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(c_err_inactive, 'Rule 4: your account is inactive. Contact the admin.');
    END IF;

    v_denied := 'Role ' || v_role || ' cannot ' || p_action || '. ';

    SELECT COUNT(*) INTO v_allowed
    FROM   users u
    JOIN   role_permissions rp ON rp.role_id = u.role_id
    WHERE  u.user_id = p_user_id
    AND    rp.action = p_action;

    IF v_allowed = 0 THEN
      CASE p_action
        WHEN 'MANAGE_USERS' THEN
          RAISE_APPLICATION_ERROR(c_err_rule4, 'Rule 4: ' || v_denied || 'Only an admin can manage user accounts.');
        WHEN 'SET_THRESHOLD' THEN
          RAISE_APPLICATION_ERROR(c_err_rule5, 'Rule 5: ' || v_denied || 'Only an admin can change the alert threshold.');
        WHEN 'APPROVE_RECORD' THEN
          RAISE_APPLICATION_ERROR(c_err_rule6, 'Rule 6: ' || v_denied || 'Only admins and analysts can approve records.');
        ELSE
          RAISE_APPLICATION_ERROR(c_err_no_access, RTRIM(v_denied));
      END CASE;
    END IF;

    g_user_id := p_user_id;
  END check_access;

  FUNCTION can_do (p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2 IS
    v_allowed PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_allowed
    FROM   users u
    JOIN   role_permissions rp ON rp.role_id = u.role_id
    WHERE  u.user_id = p_user_id
    AND    u.status = 'ACTIVE'
    AND    rp.action = p_action;
    RETURN CASE WHEN v_allowed > 0 THEN 'Y' ELSE 'N' END;
  END can_do;

  FUNCTION current_user_id RETURN NUMBER IS
  BEGIN
    RETURN g_user_id;
  END current_user_id;

END pkg_rules;
/

SHOW ERRORS
