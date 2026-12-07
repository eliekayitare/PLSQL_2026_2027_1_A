SET SERVEROUTPUT ON

DECLARE
    -- Independent January pickup ranking from individual trips.
    CURSOR c_expected_zones IS
        SELECT
            z.location_id,
            z.borough,
            z.zone_name,
            COUNT(t.trip_id) AS trip_count
        FROM taxi_zones z
        JOIN taxi_trips t
          ON t.pu_location_id = z.location_id
        WHERE t.pickup_datetime >= TIMESTAMP '2025-01-01 00:00:00'
          AND t.pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
        GROUP BY z.location_id, z.borough, z.zone_name
        ORDER BY COUNT(t.trip_id) DESC, z.location_id
        FETCH FIRST 10 ROWS ONLY;

    v_user_id     user_accounts.user_id%TYPE;
    v_results     SYS_REFCURSOR;
    v_location_id taxi_zones.location_id%TYPE;
    v_borough     taxi_zones.borough%TYPE;
    v_zone_name   taxi_zones.zone_name%TYPE;
    v_trip_count  NUMBER;
    v_rank        NUMBER := 0;
    v_top_total   NUMBER := 0;

BEGIN
    SAVEPOINT protected_pickup_test;

    -- Create a temporary active Analyst for the protected report.
    pkg_user_security.create_user(
        'pickup_report_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Pickup Report Test',
        'pickup.report.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    pkg_analyst_reports.get_top_pickup_zones(
        p_limit      => 10,
        p_results    => v_results,
        p_start_time => TIMESTAMP '2025-01-01 00:00:00',
        p_end_time   => TIMESTAMP '2025-02-01 00:00:00'
    );

    FOR expected IN c_expected_zones LOOP
        v_rank := v_rank + 1;

        FETCH v_results
        INTO v_location_id, v_borough, v_zone_name, v_trip_count;

        IF v_results%NOTFOUND THEN
            RAISE_APPLICATION_ERROR(
                -20968, 'Missing pickup-zone row at rank ' || v_rank
            );
        END IF;

        IF NVL(v_location_id, -1) <> expected.location_id
           OR NVL(v_borough, '?') <> NVL(expected.borough, '?')
           OR NVL(v_zone_name, '?') <> NVL(expected.zone_name, '?')
           OR NVL(v_trip_count, -1) <> expected.trip_count THEN
            RAISE_APPLICATION_ERROR(
                -20969, 'Pickup-zone result differs at rank ' || v_rank
            );
        END IF;

        v_top_total := v_top_total + v_trip_count;
    END LOOP;

    -- Confirm there are no extra rows.
    FETCH v_results
    INTO v_location_id, v_borough, v_zone_name, v_trip_count;

    IF v_results%FOUND OR v_rank <> 10 THEN
        RAISE_APPLICATION_ERROR(-20970, 'Expected ten pickup-zone rows.');
    END IF;

    CLOSE v_results;

    IF v_top_total <> 1238414 THEN
        RAISE_APPLICATION_ERROR(
            -20971, 'The top-ten pickup total differs from Step 28.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All ten protected pickup zones match independent SQL'
    );
    DBMS_OUTPUT.PUT_LINE(
        'PASS - Top-ten pickup total: ' ||
        TO_CHAR(v_top_total, 'FM9,999,999')
    );

    ROLLBACK TO protected_pickup_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO protected_pickup_test;
        RAISE;
END;
/