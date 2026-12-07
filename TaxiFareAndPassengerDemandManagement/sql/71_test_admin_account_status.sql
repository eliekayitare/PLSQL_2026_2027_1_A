SET SERVEROUTPUT ON

DECLARE
    v_actor_id       user_accounts.user_id%TYPE;
    v_target_id      user_accounts.user_id%TYPE;
    v_target_status  user_accounts.account_status%TYPE;
    v_login_id       NUMBER :=
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    v_changed_after  TIMESTAMP;
    v_total_audits   NUMBER;
    v_matching_audit NUMBER;

    -- Check the exact denial and verify the target status.
    PROCEDURE expect_denied (
        p_label         IN VARCHAR2,
        p_status        IN VARCHAR2,
        p_expected_code IN NUMBER
    )
    IS
        v_before user_accounts.account_status%TYPE;
        v_after  user_accounts.account_status%TYPE;
    BEGIN
        SELECT account_status
        INTO v_before
        FROM user_accounts
        WHERE user_id = v_target_id;

        BEGIN
            prc_admin_set_account_status(v_target_id, p_status);

            RAISE_APPLICATION_ERROR(
                -20990,
                p_label || ' unexpectedly succeeded.'
            );
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE <> p_expected_code THEN
                    RAISE;
                END IF;
        END;

        SELECT account_status
        INTO v_after
        FROM user_accounts
        WHERE user_id = v_target_id;

        IF v_after <> v_before THEN
            RAISE_APPLICATION_ERROR(
                -20991,
                'Denied action changed the target account.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('PASS - ' || p_label);
    END expect_denied;

BEGIN
    SAVEPOINT admin_status_test;

    -- Both accounts start as INACTIVE.
    -- The password values are disposable test placeholders.
    pkg_user_security.create_user(
        'admin_status_test_actor',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Administrator Test Actor',
        'admin.status.actor@example.invalid',
        v_actor_id
    );

    pkg_user_security.create_user(
        'admin_status_test_target',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Account Status Target',
        'admin.status.target@example.invalid',
        v_target_id
    );

    pkg_user_security.set_account_status(v_actor_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_login_id, v_actor_id);

    -- 1. An Analyst cannot activate another account.
    pkg_user_security.assign_role(v_actor_id, 'ANALYST');

    expect_denied(
        'Active Analyst denied account-status change',
        'ACTIVE',
        -20032
    );

    -- 2. An Operator cannot activate another account.
    pkg_user_security.revoke_role(v_actor_id, 'ANALYST');
    pkg_user_security.assign_role(v_actor_id, 'OPERATOR');

    expect_denied(
        'Active Operator denied account-status change',
        'ACTIVE',
        -20032
    );

    -- 3. An active Administrator can activate the target.
    pkg_user_security.revoke_role(v_actor_id, 'OPERATOR');
    pkg_user_security.assign_role(v_actor_id, 'ADMINISTRATOR');

    v_changed_after := CAST(SYSTIMESTAMP AS TIMESTAMP);

    prc_admin_set_account_status(v_target_id, 'ACTIVE');

    SELECT account_status
    INTO v_target_status
    FROM user_accounts
    WHERE user_id = v_target_id;

    IF v_target_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(
            -20992,
            'Administrator did not activate the target account.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Active Administrator activated the target account'
    );

    -- 4. Deactivate the actor, then attempt to deactivate the target.
    pkg_user_security.set_account_status(v_actor_id, 'INACTIVE');

    expect_denied(
        'Inactive Administrator denied account-status change',
        'INACTIVE',
        -20031
    );

    -- 5. Exactly one status change should be recorded for the target.
    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN user_id = v_actor_id
             AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
             AND DBMS_LOB.SUBSTR(old_values, 100, 1) =
                 'ACCOUNT_STATUS=INACTIVE'
             AND DBMS_LOB.SUBSTR(new_values, 100, 1) =
                 'ACCOUNT_STATUS=ACTIVE'
             AND action_at BETWEEN v_changed_after
                               AND CAST(SYSTIMESTAMP AS TIMESTAMP)
            THEN 1
        END)
    INTO v_total_audits, v_matching_audit
    FROM audit_log
    WHERE table_name = 'USER_ACCOUNTS'
      AND action_type = 'ACCOUNT_STATUS_CHANGED'
      AND record_id = TO_CHAR(v_target_id);

    IF v_total_audits <> 1 OR v_matching_audit <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20993,
            'Expected one audit row with the correct actor, target, '
            || 'statuses and timestamp.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Audit verified actor ' || v_actor_id ||
        ', target ' || v_target_id ||
        ', INACTIVE to ACTIVE, Oracle login and timestamp'
    );

    ROLLBACK TO admin_status_test;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary accounts, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO admin_status_test;
        RAISE;
END;
/