SET SERVEROUTPUT ON

DECLARE
    v_user_id user_accounts.user_id%TYPE;
    v_rule_id alert_rules.rule_id%TYPE;
    v_count   NUMBER;

    PROCEDURE expect_error (
        p_name      IN VARCHAR2,
        p_operator  IN VARCHAR2,
        p_threshold IN NUMBER,
        p_location  IN NUMBER,
        p_expected  IN NUMBER
    )
    IS
        v_unused_rule_id NUMBER;
    BEGIN
        BEGIN
            prc_admin_create_forecast_rule(
                p_rule_name           => p_name,
                p_comparison_operator => p_operator,
                p_threshold_value     => p_threshold,
                p_rule_id             => v_unused_rule_id,
                p_location_id         => p_location
            );
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20890, 'Expected rule creation to raise error ' || p_expected
        );
    END expect_error;

BEGIN
    SAVEPOINT admin_forecast_rule_test;

    -- Create a temporary active Analyst.
    pkg_user_security.create_user(
        'admin_forecast_rule_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Forecast Rule Test',
        'admin.forecast.rule.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    -- Temporarily map the current Oracle login to the test account.
    UPDATE taxi_login_map
    SET user_id = v_user_id
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20891, 'Expected one session mapping.');
    END IF;

    -- 1. An Analyst without the Administrator role is denied.
    expect_error('TEST_ADMIN_FORECAST_RULE', '>=', 2847, NULL, -20032);

    -- 2. An inactive account is denied.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');

    expect_error('TEST_ADMIN_FORECAST_RULE', '>=', 2847, NULL, -20031);

    SELECT COUNT(*)
    INTO v_count
    FROM alert_rules
    WHERE rule_name = 'TEST_ADMIN_FORECAST_RULE';

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20892, 'A denied call created a rule.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Analyst and inactive account denied rule creation'
    );

    -- Make the temporary account an active Administrator.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'ADMINISTRATOR');

    -- 3. Invalid inputs must be rejected.
    expect_error(NULL, '>=', 2847, NULL, -20120);
    expect_error('TEST_INVALID_OPERATOR', '!=', 2847, NULL, -20121);
    expect_error('TEST_INVALID_THRESHOLD', '>=', -1, NULL, -20122);
    expect_error('TEST_INVALID_ZONE', '>=', 2847, -1, -20123);

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Invalid name, operator, threshold and zone rejected'
    );

    -- 4. Create the valid test rule.
    prc_admin_create_forecast_rule(
        p_rule_name           => 'TEST_ADMIN_FORECAST_RULE',
        p_comparison_operator => '>=',
        p_threshold_value     => 2847,
        p_rule_id             => v_rule_id,
        p_location_id         => NULL
    );

    SELECT COUNT(*)
    INTO v_count
    FROM alert_rules
    WHERE rule_id = v_rule_id
      AND rule_name = 'TEST_ADMIN_FORECAST_RULE'
      AND metric_name = 'FORECAST_DAILY_PICKUPS'
      AND comparison_operator = '>='
      AND threshold_value = 2847
      AND window_minutes = 1440
      AND location_id IS NULL
      AND is_active = 'Y';

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20893, 'Created rule details differ.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Administrator created the expected daily forecast rule'
    );

    -- 5. Verify the actor and rule were recorded in the audit log.
    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE user_id = v_user_id
      AND db_username = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND action_type = 'ALERT_RULE_CREATED'
      AND table_name = 'ALERT_RULES'
      AND record_id = TO_CHAR(v_rule_id)
      AND action_at IS NOT NULL;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20894, 'Expected one rule audit entry.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Audit recorded the Administrator and rule'
    );

    -- 6. A duplicate name must be rejected.
    expect_error('TEST_ADMIN_FORECAST_RULE', '>=', 2847, NULL, -20124);

    SELECT COUNT(*)
    INTO v_count
    FROM alert_rules
    WHERE rule_name = 'TEST_ADMIN_FORECAST_RULE';

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20895, 'Expected one test rule.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Duplicate rule name rejected'
    );

    ROLLBACK TO admin_forecast_rule_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, rule and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO admin_forecast_rule_test;
        RAISE;
END;
/