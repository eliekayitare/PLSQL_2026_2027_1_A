SET SERVEROUTPUT ON

DECLARE
    v_actor_id       user_accounts.user_id%TYPE;
    v_target_id      user_accounts.user_id%TYPE;
    v_role_id        roles.role_id%TYPE;
    v_account_status user_accounts.account_status%TYPE;
    v_role_status    user_role_assignments.assignment_status%TYPE;
    v_count          NUMBER;

    PROCEDURE check_audit (
        p_action      IN VARCHAR2,
        p_table_name  IN VARCHAR2,
        p_record_id   IN VARCHAR2,
        p_old_value   IN VARCHAR2,
        p_new_value   IN VARCHAR2
    )
    IS
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM audit_log
        WHERE action_type = p_action
          AND table_name = p_table_name
          AND record_id = p_record_id
          AND user_id = v_actor_id
          AND db_username = 'TAXI_ACCESS_TEST'
          AND DBMS_LOB.SUBSTR(old_values, 100, 1) = p_old_value
          AND DBMS_LOB.SUBSTR(new_values, 100, 1) = p_new_value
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
    SELECT user_id
    INTO v_actor_id
    FROM user_accounts
    WHERE username = 'separate_analyst_test';

    SELECT user_id, account_status
    INTO v_target_id, v_account_status
    FROM user_accounts
    WHERE username = 'separate_admin_test_target';

    SELECT r.role_id, a.assignment_status
    INTO v_role_id, v_role_status
    FROM roles r
    JOIN user_role_assignments a ON a.role_id = r.role_id
    WHERE r.role_name = 'ANALYST'
      AND a.user_id = v_target_id;

    IF v_account_status <> 'ACTIVE' OR v_role_status <> 'REVOKED' THEN
        RAISE_APPLICATION_ERROR(
            -20995,
            'Unexpected target account or Analyst role status.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Target account is ACTIVE and Analyst role is REVOKED'
    );

    check_audit(
        'ACCOUNT_STATUS_CHANGED',
        'USER_ACCOUNTS',
        TO_CHAR(v_target_id),
        'ACCOUNT_STATUS=INACTIVE',
        'ACCOUNT_STATUS=ACTIVE'
    );

    check_audit(
        'ROLE_ASSIGNED',
        'USER_ROLE_ASSIGNMENTS',
        TO_CHAR(v_target_id) || ':' || TO_CHAR(v_role_id),
        'ASSIGNMENT_STATUS=NONE',
        'ASSIGNMENT_STATUS=ACTIVE'
    );

    check_audit(
        'ROLE_REVOKED',
        'USER_ROLE_ASSIGNMENTS',
        TO_CHAR(v_target_id) || ':' || TO_CHAR(v_role_id),
        'ASSIGNMENT_STATUS=ACTIVE',
        'ASSIGNMENT_STATUS=REVOKED'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Actor user ID: ' || v_actor_id ||
        ' | Target user ID: ' || v_target_id ||
        ' | Oracle login: TAXI_ACCESS_TEST'
    );
END;
/