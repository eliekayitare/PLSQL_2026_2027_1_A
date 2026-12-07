SET SERVEROUTPUT ON

DECLARE
    v_actor_id    user_accounts.user_id%TYPE;
    v_target_id   user_accounts.user_id%TYPE;
    v_role_id     roles.role_id%TYPE;
    v_login_id    NUMBER :=
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
    v_record_id   audit_log.record_id%TYPE;
    v_count       NUMBER;

    -- Check one expected audit entry for the target role.
    PROCEDURE check_audit (
        p_action     IN VARCHAR2,
        p_old_status IN VARCHAR2,
        p_new_status IN VARCHAR2
    )
    IS
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM audit_log
        WHERE table_name = 'USER_ROLE_ASSIGNMENTS'
          AND record_id = v_record_id
          AND action_type = p_action
          AND user_id = v_actor_id
          AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
          AND DBMS_LOB.SUBSTR(old_values, 100, 1) =
              'ASSIGNMENT_STATUS=' || p_old_status
          AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
              'ASSIGNMENT_STATUS=' || p_new_status
          AND action_at IS NOT NULL;

        IF v_count <> 1 THEN
            RAISE_APPLICATION_ERROR(
                -20994,
                'Expected one matching audit entry for ' || p_action
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'PASS - ' || p_action || ' recorded with actor and target'
        );
    END check_audit;

BEGIN
    SAVEPOINT role_audit_test;

    -- These are disposable accounts with test-only placeholders.
    pkg_user_security.create_user(
        'role_audit_test_actor',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Role Audit Actor',
        'role.audit.actor@example.invalid',
        v_actor_id
    );

    pkg_user_security.create_user(
        'role_audit_test_target',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Role Audit Target',
        'role.audit.target@example.invalid',
        v_target_id
    );

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_login_id, v_actor_id);

    SELECT role_id
    INTO v_role_id
    FROM roles
    WHERE role_name = 'ANALYST';

    v_record_id := TO_CHAR(v_target_id) || ':' || TO_CHAR(v_role_id);

    -- 1. Assign the Analyst role.
    pkg_user_security.assign_role(v_target_id, 'ANALYST');
    check_audit('ROLE_ASSIGNED', 'NONE', 'ACTIVE');

    -- 2. Revoke it.
    pkg_user_security.revoke_role(v_target_id, 'ANALYST');
    check_audit('ROLE_REVOKED', 'ACTIVE', 'REVOKED');

    -- 3. Assigning the revoked role again reactivates it.
    pkg_user_security.assign_role(v_target_id, 'ANALYST');
    check_audit('ROLE_REACTIVATED', 'REVOKED', 'ACTIVE');

    DBMS_OUTPUT.PUT_LINE(
        'Actor user ID: ' || v_actor_id ||
        ' | Target user ID: ' || v_target_id ||
        ' | Analyst role ID: ' || v_role_id
    );

    ROLLBACK TO role_audit_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary accounts, mapping, assignments and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO role_audit_test;
        RAISE;
END;
/