-- =====================================================================
-- ColdChain Watch - Phase 2: pkg_security  (Business Rule 1)
-- "Any user whose account is inactive is blocked from all actions; every
--  PL/SQL procedure verifies both user active status and role permission."
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
-- Every other package will call pkg_security.check_access FIRST.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_security AS
  -- p_allowed_roles: one role or a comma list, e.g. 'ADMIN' or 'FARMER,TRANSPORTER'
  PROCEDURE check_access (p_user_id IN NUMBER, p_allowed_roles IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

  PROCEDURE check_access (p_user_id IN NUMBER, p_allowed_roles IN VARCHAR2) IS
    v_active app_users.is_active%TYPE;
    v_role   roles.role_name%TYPE;
  BEGIN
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
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
  END check_access;

END pkg_security;
/

-- ---- TESTS: run these ONE BY ONE after the package is created ----
-- EXEC pkg_security.check_access(1, 'ADMIN');     -- passes: "PL/SQL procedure successfully completed."
-- EXEC pkg_security.check_access(1, 'FARMER');    -- ORA-20002 Role ADMIN is not allowed to do this action.
-- EXEC pkg_security.check_access(999, 'ADMIN');   -- ORA-20003 User 999 does not exist.
