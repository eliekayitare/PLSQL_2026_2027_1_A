-- =============================================================================
-- 03_util.sql  --  Connect as TM to TM_PRIMARY
-- Standalone utilities: tm_param (result-cached config reader), tm_log,
-- check_access (role + active-user guard used by every package)
-- =============================================================================

-- ---------------------------------------------------------------------------
-- tm_param: result-cached config lookup (single DB read per session)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tm_param(p_name IN VARCHAR2) RETURN NUMBER
  RESULT_CACHE RELIES_ON (config)
IS
  v_val NUMBER;
BEGIN
  SELECT num_value INTO v_val FROM config WHERE name = p_name;
  RETURN v_val;
END tm_param;
/

CREATE OR REPLACE FUNCTION tm_param_str(p_name IN VARCHAR2) RETURN VARCHAR2
  RESULT_CACHE RELIES_ON (config)
IS
  v_val VARCHAR2(500);
BEGIN
  SELECT str_value INTO v_val FROM config WHERE name = p_name;
  RETURN v_val;
END tm_param_str;
/

-- ---------------------------------------------------------------------------
-- tm_log: autonomous-transaction event logger
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE tm_log(
  p_source IN VARCHAR2,
  p_msg    IN VARCHAR2,
  p_level  IN VARCHAR2 DEFAULT 'INFO'
) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  INSERT INTO event_log(source, message, log_level)
  VALUES (p_source, SUBSTR(p_msg,1,2000), p_level);
  COMMIT;
END tm_log;
/

-- ---------------------------------------------------------------------------
-- check_access: enforces role-based access and active-user rule
-- Called at the start of every procedure that modifies or queries data.
-- p_required_roles is a comma-separated list, e.g. 'ADMIN,ANALYST'
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE check_access(p_required_roles IN VARCHAR2) IS
  v_role   app_user.role_name%TYPE;
  v_active app_user.is_active%TYPE;
BEGIN
  BEGIN
    SELECT role_name, is_active
    INTO   v_role, v_active
    FROM   app_user
    WHERE  username = SYS_CONTEXT('USERENV','SESSION_USER');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'User not registered: '
        || SYS_CONTEXT('USERENV','SESSION_USER'));
  END;

  IF v_active = 0 THEN
    RAISE_APPLICATION_ERROR(-20001,
      'Account inactive: ' || SYS_CONTEXT('USERENV','SESSION_USER'));
  END IF;

  IF INSTR(',' || p_required_roles || ',', ',' || v_role || ',') = 0 THEN
    RAISE_APPLICATION_ERROR(-20002,
      'Access denied: role ' || v_role || ' cannot perform this action');
  END IF;
END check_access;
/
