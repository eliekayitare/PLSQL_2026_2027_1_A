SET SERVEROUTPUT ON

DECLARE
    v_user_id        user_accounts.user_id%TYPE;
    v_login_id       NUMBER := TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
    v_report_count   NUMBER;
    v_expected_count NUMBER;

    -- A denial passes only if the report raises the expected error.
    PROCEDURE expect_denied(p_case VARCHAR2, p_expected_code NUMBER) IS
        v_result NUMBER;
    BEGIN
        BEGIN
            v_result := fn_analyst_total_trips();
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE <> p_expected_code THEN
                    RAISE;
                END IF;
                DBMS_OUTPUT.PUT_LINE('PASS - ' || p_case);
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(-20990, p_case || ' unexpectedly returned a count.');
    END expect_denied;

BEGIN
    SAVEPOINT analyst_report_test;

    -- 1. The new mapping table has no entry for this login yet.
    expect_denied('Unmapped login denied', -20074);

    pkg_user_security.create_user(
        'trip_report_test_user',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Report Test User',
        'trip.report.test@example.invalid',
        v_user_id
    );

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_login_id, v_user_id);

    -- 2. An active Operator lacks the Analyst role.
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    expect_denied('Active Operator without Analyst role denied', -20032);

    -- 3. Grant the Analyst role and verify the actual report result.
    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    v_report_count := fn_analyst_total_trips();

    SELECT COUNT(*) INTO v_expected_count FROM taxi_trips;

    IF v_report_count IS NULL OR v_report_count <> v_expected_count THEN
        RAISE_APPLICATION_ERROR(-20991, 'Report count differs from TAXI_TRIPS.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Active Analyst received ' ||
        TO_CHAR(v_report_count, 'FM999,999,999,990') || ' accepted trips'
    );

    -- 4. Deactivate the account while it still has the Analyst role.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    expect_denied('Inactive Analyst denied', -20031);

    ROLLBACK TO analyst_report_test;
    DBMS_OUTPUT.PUT_LINE('Test account, login mapping and role changes rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO analyst_report_test;
        RAISE;
END;
/