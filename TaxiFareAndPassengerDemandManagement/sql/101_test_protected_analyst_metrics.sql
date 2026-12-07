SET SERVEROUTPUT ON

DECLARE
    v_user_id user_accounts.user_id%TYPE;

    v_expected_revenue NUMBER;
    v_expected_fare    NUMBER;
    v_expected_distance NUMBER;

    v_revenue NUMBER;
    v_fare    NUMBER;
    v_distance NUMBER;

    -- Call one protected metric.
    FUNCTION get_metric(p_metric NUMBER)
        RETURN NUMBER
    IS
    BEGIN
        CASE p_metric
            WHEN 1 THEN
                RETURN pkg_analyst_metrics.get_total_revenue();

            WHEN 2 THEN
                RETURN pkg_analyst_metrics.get_average_fare();

            WHEN 3 THEN
                RETURN pkg_analyst_metrics.get_average_distance();

            ELSE
                RAISE_APPLICATION_ERROR(-20980, 'Unknown metric.');
        END CASE;
    END get_metric;

    -- Check that a metric raises the expected access error.
    PROCEDURE expect_denied (
        p_metric        IN NUMBER,
        p_expected_code IN NUMBER
    )
    IS
        v_value NUMBER;
    BEGIN
        BEGIN
            v_value := get_metric(p_metric);
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = p_expected_code THEN
                    RETURN;
                END IF;

                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20981,
            'Metric ' || p_metric || ' unexpectedly allowed access.'
        );
    END expect_denied;

BEGIN
    SAVEPOINT analyst_metrics_test;

    -- Create a temporary active Analyst.
    pkg_user_security.create_user(
        'analyst_metrics_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Analyst Metrics Test',
        'analyst.metrics.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    -- Calculate expected values directly from accepted trips.
    SELECT
        ROUND(NVL(SUM(total_amount), 0), 2),
        NVL(ROUND(AVG(fare_amount), 2), 0),
        NVL(ROUND(AVG(trip_distance), 2), 0)
    INTO
        v_expected_revenue,
        v_expected_fare,
        v_expected_distance
    FROM taxi_trips;

    -- Compare the protected metrics with the independent query.
    v_revenue  := get_metric(1);
    v_fare     := get_metric(2);
    v_distance := get_metric(3);

    IF v_revenue IS NULL OR v_revenue <> v_expected_revenue
       OR v_fare IS NULL OR v_fare <> v_expected_fare
       OR v_distance IS NULL OR v_distance <> v_expected_distance THEN
        RAISE_APPLICATION_ERROR(
            -20982,
            'One or more protected metrics differ from the independent query.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All three protected metrics match independent SQL'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Total revenue: ' ||
        TO_CHAR(v_revenue, 'FM999,999,999,999,990.00')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average fare: ' || TO_CHAR(v_fare, 'FM999,999,990.00')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average distance: ' || TO_CHAR(v_distance, 'FM999,999,990.00')
    );

    -- An inactive account must be denied all three metrics.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');

    FOR metric_number IN 1..3 LOOP
        expect_denied(metric_number, -20031);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied all three metrics'
    );

    -- An active Operator without the Analyst role must also be denied.
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    FOR metric_number IN 1..3 LOOP
        expect_denied(metric_number, -20032);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator denied all three metrics'
    );

    ROLLBACK TO analyst_metrics_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO analyst_metrics_test;
        RAISE;
END;
/