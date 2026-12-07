SET SERVEROUTPUT ON

DECLARE
    v_actor_id  user_accounts.user_id%TYPE;
    v_target_id user_accounts.user_id%TYPE;
    v_role_id   roles.role_id%TYPE;
    v_login_id  NUMBER :=
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
    v_count     NUMBER;

    PROCEDURE expect_denied (
        p_label         IN VARCHAR2,
        p_expected_code IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            prc_admin_assign_role(v_target_id, 'OPERATOR');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE <> p_expected_code THEN
                    RAISE;
                END IF;

                -- Confirm the denied call created no Operator assignment.
                SELECT COUNT(*)
                INTO v_count
                FROM user_role_assignments a
                JOIN roles r ON r.role_id = a.role_id
                WHERE a.user_id = v_target_id
                  AND r.role_name = 'OPERATOR';

                IF v_count <> 0 THEN
                    RAISE_APPLICATION_ERROR(
                        -20995,
                        'Denied call left an Operator assignment.'
                    );
                END IF;

                DBMS_OUTPUT.PUT_LINE('PASS - ' || p_label);
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(
            -20996,
            p_label || ' unexpectedly succeeded.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT admin_role_test;

    -- Temporary accounts with test-only password placeholders.
    pkg_user_security.create_user(
        'admin_role_test_actor',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Role Test Actor',
        'admin.role.actor@example.invalid',
        v_actor_id
    );

    pkg_user_security.create_user(
        'admin_role_test_target',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Role Test Target',
        'admin.role.target@example.invalid',
        v_target_id
    );

    pkg_user_security.set_account_status(v_actor_id, 'ACTIVE');
    pkg_user_security.assign_role(v_actor_id, 'ANALYST');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_login_id, v_actor_id);

    -- 1. An Analyst cannot assign a role to another user.
    expect_denied('Active Analyst denied role assignment', -20032);

    -- 2. Give the actor the Administrator role and assign Analyst.
    pkg_user_security.revoke_role(v_actor_id, 'ANALYST');
    pkg_user_security.assign_role(v_actor_id, 'ADMINISTRATOR');

    prc_admin_assign_role(v_target_id, 'ANALYST');

    SELECT r.role_id
    INTO v_role_id
    FROM roles r
    JOIN user_role_assignments a ON a.role_id = r.role_id
    WHERE a.user_id = v_target_id
      AND r.role_name = 'ANALYST'
      AND a.assignment_status = 'ACTIVE';

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Active Administrator assigned the Analyst role'
    );

    -- 3. Verify who assigned the role and which assignment changed.
    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE action_type = 'ROLE_ASSIGNED'
      AND table_name = 'USER_ROLE_ASSIGNMENTS'
      AND record_id = TO_CHAR(v_target_id) || ':' || TO_CHAR(v_role_id)
      AND user_id = v_actor_id
      AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND DBMS_LOB.SUBSTR(old_values, 100, 1) =
          'ASSIGNMENT_STATUS=NONE'
      AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
          'ASSIGNMENT_STATUS=ACTIVE'
      AND action_at IS NOT NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20997,
            'Expected one matching role-assignment audit entry.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Audit recorded actor, target, role and status change'
    );

    -- 4. The Administrator role remains assigned, but the account is inactive.
    pkg_user_security.set_account_status(v_actor_id, 'INACTIVE');

    expect_denied('Inactive Administrator denied role assignment', -20031);

    ROLLBACK TO admin_role_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary accounts, mapping, assignments and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO admin_role_test;
        RAISE;
END;
/