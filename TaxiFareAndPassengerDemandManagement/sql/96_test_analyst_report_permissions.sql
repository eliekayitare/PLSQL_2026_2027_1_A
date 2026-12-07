SET SERVEROUTPUT ON

DECLARE
    v_user_id user_accounts.user_id%TYPE;
    v_results SYS_REFCURSOR;

    -- Call one of the five reports for January 2025.
    PROCEDURE open_report(p_report NUMBER)
    IS
    BEGIN
        CASE p_report
            WHEN 1 THEN
                pkg_analyst_reports.get_top_pickup_zones(
                    p_limit      => 10,
                    p_results    => v_results,
                    p_start_time => TIMESTAMP '2025-01-01 00:00:00',
                    p_end_time   => TIMESTAMP '2025-02-01 00:00:00'
                );

            WHEN 2 THEN
                pkg_analyst_reports.get_peak_hours(
                    DATE '2025-01-01', DATE '2025-02-01', v_results
                );

            WHEN 3 THEN
                pkg_analyst_reports.get_weekday_demand(
                    DATE '2025-01-01', DATE '2025-02-01', v_results
                );

            WHEN 4 THEN
                pkg_analyst_reports.get_fare_distance_summary(
                    DATE '2025-01-01', DATE '2025-02-01', v_results
                );

            WHEN 5 THEN
                pkg_analyst_reports.get_top_fare_zones(
                    DATE '2025-01-01', DATE '2025-02-01', v_results
                );
        END CASE;
    END open_report;

    -- Verify that a report raises the expected access error.
    PROCEDURE expect_denied (
        p_report        IN NUMBER,
        p_expected_code IN NUMBER
    )
    IS
    BEGIN
        BEGIN
            open_report(p_report);
            CLOSE v_results;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;
                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20990,
            'Report ' || p_report || ' unexpectedly allowed access.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT analyst_reports_test;

    -- Create a temporary account and link it to this Oracle session.
    pkg_user_security.create_user(
        'analyst_reports_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Analyst Reports Test',
        'analyst.reports.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    -- 1. An active Analyst can open each report cursor.
    FOR report_number IN 1..5 LOOP
        open_report(report_number);
        CLOSE v_results;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Active Analyst opened all five January report cursors'
    );

    -- 2. An inactive account is denied all five reports.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');

    FOR report_number IN 1..5 LOOP
        expect_denied(report_number, -20031);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied all five reports'
    );

    -- 3. An active Operator without the Analyst role is denied.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    FOR report_number IN 1..5 LOOP
        expect_denied(report_number, -20032);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator denied all five reports'
    );

    ROLLBACK TO analyst_reports_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO analyst_reports_test;
        RAISE;
END;
/