-- 06: PKG_SECURITY: every action checks WHO the person is and WHAT their role may do
--  Needs: APP_USER, AUDIT_LOG and the audit sequence from Step B.

-- =====================================================================
-- PART 1: allow AUDIT_LOG to record a refused attempt
-- =====================================================================
ALTER TABLE audit_log DROP CONSTRAINT ck_audit_action;
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_action
    CHECK (action IN ('INSERT', 'UPDATE', 'DELETE', 'DENIED'));

-- =====================================================================
-- PART 2: the package
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_security AS

    -- Custom exception: the person is not allowed to do this action
    e_not_allowed EXCEPTION;
    PRAGMA EXCEPTION_INIT (e_not_allowed, -20020);

    -- Functions
    FUNCTION get_role   (p_username IN VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;
    FUNCTION is_allowed (p_action   IN VARCHAR2,
                         p_username IN VARCHAR2 DEFAULT NULL) RETURN BOOLEAN;

    -- Procedure: call this at the start of every action
    PROCEDURE check_permission (p_action IN VARCHAR2);

END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    ------------------------------------------------------------------
    -- Which role does this person have in APP_USER? (NULL = not registered)
    -- With no name given, it uses the user who is logged in right now.
    ------------------------------------------------------------------
    FUNCTION get_role (p_username IN VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
        v_user VARCHAR2(130) := UPPER(NVL(p_username, SYS_CONTEXT('USERENV', 'SESSION_USER')));
        v_role app_user.role_name%TYPE;
    BEGIN
        SELECT role_name
          INTO v_role
          FROM app_user
         WHERE UPPER(username) = v_user;
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END get_role;

    ------------------------------------------------------------------
    -- May this person do this action?
    -- Actions: LOAD, INSERT, UPDATE, DELETE, VIEW, MANAGE_USERS
    ------------------------------------------------------------------
    FUNCTION is_allowed (p_action   IN VARCHAR2,
                         p_username IN VARCHAR2 DEFAULT NULL) RETURN BOOLEAN IS
        v_role app_user.role_name%TYPE := get_role(p_username);
    BEGIN
        IF v_role IS NULL THEN
            RETURN FALSE;                                   -- not registered
        ELSIF v_role = 'MIGRATION_ADMIN' THEN
            RETURN TRUE;                                    -- admin: everything
        ELSIF v_role = 'DATA_ENTRY_USER' THEN
            RETURN UPPER(p_action) IN ('INSERT', 'UPDATE', 'VIEW');
        ELSIF v_role = 'ANALYST_USER' THEN
            RETURN UPPER(p_action) = 'VIEW';
        END IF;
        RETURN FALSE;
    END is_allowed;

    ------------------------------------------------------------------
    -- Writes the refused attempt to AUDIT_LOG.
    -- AUTONOMOUS_TRANSACTION keeps this row even though the action is stopped with an error.
    ------------------------------------------------------------------
    PROCEDURE log_denied (p_action IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO audit_log (table_name, action, old_value, changed_by)
        VALUES ('SECURITY', 'DENIED',
                SUBSTR('Attempted action: ' || p_action, 1, 500),
                SUBSTR(SYS_CONTEXT('USERENV', 'SESSION_USER'), 1, 50));
        COMMIT;
    END log_denied;

    ------------------------------------------------------------------
    -- Stops the action with our own error if the person is not allowed
    ------------------------------------------------------------------
    PROCEDURE check_permission (p_action IN VARCHAR2) IS
    BEGIN
        IF NOT is_allowed(p_action) THEN
            log_denied(p_action);
            RAISE_APPLICATION_ERROR(-20020,
                'Not allowed: this user cannot do ' || UPPER(p_action));
        END IF;
    END check_permission;

END pkg_security;
/

-- =====================================================================
-- PART 3: register project as admin (otherwise your own load will be refused later)
-- =====================================================================
INSERT INTO app_user (username, full_name, role_name)
VALUES ('project', 'Table owner', 'MIGRATION_ADMIN');
COMMIT;

-- =====================================================================
-- PART 4: test it (works without logging in as the other users)
-- =====================================================================
SET SERVEROUTPUT ON;
 BEGIN
     FOR r IN (SELECT username, role_name FROM app_user ORDER BY user_id) LOOP
         DBMS_OUTPUT.PUT_LINE(RPAD(r.username, 12) || RPAD(r.role_name, 18) ||
             ' VIEW:'   || CASE WHEN pkg_security.is_allowed('VIEW',   r.username) THEN 'yes' ELSE 'NO' END ||
             ' INSERT:' || CASE WHEN pkg_security.is_allowed('INSERT', r.username) THEN 'yes' ELSE 'NO' END ||
             ' DELETE:' || CASE WHEN pkg_security.is_allowed('DELETE', r.username) THEN 'yes' ELSE 'NO' END);
     END LOOP;
 END;
 /
 

SELECT pkg_security.get_role FROM dual;          
SELECT pkg_security.get_role('nobody') FROM dual;