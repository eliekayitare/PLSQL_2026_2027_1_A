SET SERVEROUTPUT ON

DECLARE
    c_start_day CONSTANT DATE := DATE '2025-01-01';
    c_end_day   CONSTANT DATE := DATE '2025-02-01';

    -- Independent fare ranking from individual taxi trips.
    CURSOR c_expected_zones IS
        SELECT
            z.location_id,
            z.borough,
            z.zone_name,
            COUNT(*) AS pickup_trips,
            ROUND(AVG(t.fare_amount), 2) AS avg_fare_usd,
            SUM(t.fare_amount) AS zone_fare_usd,
            SUM(SUM(t.fare_amount)) OVER () AS all_zones_fare_usd
        FROM taxi_trips t
        JOIN taxi_zones z
          ON z.location_id = t.pu_location_id
        WHERE t.pickup_datetime >= c_start_day
          AND t.pickup_datetime < c_end_day
        GROUP BY z.location_id, z.borough, z.zone_name
        ORDER BY zone_fare_usd DESC NULLS LAST, z.location_id
        FETCH FIRST 10 ROWS ONLY;

    TYPE t_hour_labels IS TABLE OF VARCHAR2(5) INDEX BY PLS_INTEGER;
    TYPE t_numbers IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

    v_expected_hours  t_hour_labels;
    v_expected_counts t_numbers;
    v_expected_pcts   t_numbers;

    v_user_id       user_accounts.user_id%TYPE;
    v_results       SYS_REFCURSOR;
    v_hour_label    VARCHAR2(5);
    v_pickup_trips  NUMBER;
    v_pct_of_period NUMBER;
    v_period_total  NUMBER;
    v_rows          NUMBER := 0;

    v_trips        NUMBER;
    v_avg_fare     NUMBER;
    v_avg_distance NUMBER;
    v_total_fare   NUMBER;

    v_zone c_expected_zones%ROWTYPE;
    v_rank NUMBER := 0;

BEGIN
    SAVEPOINT protected_report_values_test;

    -- Use a temporary active Analyst for the protected calls.
    pkg_user_security.create_user(
        'report_values_test',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Report Values Test',
        'report.values.test@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    -- Expected peak-hour results from Step 28.
    v_expected_hours(1) := '18:00';
    v_expected_hours(2) := '17:00';
    v_expected_hours(3) := '15:00';
    v_expected_hours(4) := '16:00';
    v_expected_hours(5) := '19:00';

    v_expected_counts(1) := 236524;
    v_expected_counts(2) := 229310;
    v_expected_counts(3) := 204470;
    v_expected_counts(4) := 203069;
    v_expected_counts(5) := 200596;

    v_expected_pcts(1) := 7.27;
    v_expected_pcts(2) := 7.05;
    v_expected_pcts(3) := 6.29;
    v_expected_pcts(4) := 6.24;
    v_expected_pcts(5) := 6.17;

    -- 1. Verify all five protected peak-hour rows.
    pkg_analyst_reports.get_peak_hours(
        c_start_day, c_end_day, v_results
    );

    LOOP
        FETCH v_results INTO
            v_hour_label, v_pickup_trips, v_pct_of_period, v_period_total;
        EXIT WHEN v_results%NOTFOUND;

        v_rows := v_rows + 1;

        IF v_rows > 5 THEN
            RAISE_APPLICATION_ERROR(-20960, 'More than five peak-hour rows.');
        END IF;

        IF NVL(v_hour_label, '?') <> v_expected_hours(v_rows)
           OR NVL(v_pickup_trips, -1) <> v_expected_counts(v_rows)
           OR NVL(v_pct_of_period, -1) <> v_expected_pcts(v_rows)
           OR NVL(v_period_total, -1) <> 3253288 THEN
            RAISE_APPLICATION_ERROR(
                -20961, 'Peak-hour result differs at rank ' || v_rows
            );
        END IF;
    END LOOP;

    CLOSE v_results;

    IF v_rows <> 5 THEN
        RAISE_APPLICATION_ERROR(-20962, 'Expected five peak-hour rows.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All five protected peak-hour results match January'
    );

    -- 2. Verify the protected fare and distance summary.
    pkg_analyst_reports.get_fare_distance_summary(
        c_start_day, c_end_day, v_results
    );

    FETCH v_results INTO v_trips, v_avg_fare, v_avg_distance, v_total_fare;

    IF v_results%NOTFOUND
       OR NVL(v_trips, -1) <> 3253288
       OR NVL(v_avg_fare, -1) <> 18.22
       OR NVL(v_avg_distance, -1) <> 5.51
       OR NVL(v_total_fare, -1) <> 59272730.71 THEN
        RAISE_APPLICATION_ERROR(-20963, 'January fare summary differs.');
    END IF;

    FETCH v_results INTO v_trips, v_avg_fare, v_avg_distance, v_total_fare;

    IF v_results%FOUND THEN
        RAISE_APPLICATION_ERROR(-20964, 'Expected one fare summary row.');
    END IF;

    CLOSE v_results;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Protected fare and distance summary matches January'
    );

    -- 3. Verify each protected fare-zone row against individual trips.
    pkg_analyst_reports.get_top_fare_zones(
        c_start_day, c_end_day, v_results
    );

    FOR expected IN c_expected_zones LOOP
        v_rank := v_rank + 1;
        FETCH v_results INTO v_zone;

        IF v_results%NOTFOUND THEN
            RAISE_APPLICATION_ERROR(
                -20965, 'Missing fare-zone row at rank ' || v_rank
            );
        END IF;

        IF NVL(v_zone.location_id, -1) <> expected.location_id
           OR NVL(v_zone.borough, '?') <> NVL(expected.borough, '?')
           OR NVL(v_zone.zone_name, '?') <> expected.zone_name
           OR NVL(v_zone.pickup_trips, -1) <> expected.pickup_trips
           OR NVL(v_zone.avg_fare_usd, -1) <> expected.avg_fare_usd
           OR NVL(v_zone.zone_fare_usd, -1) <> expected.zone_fare_usd
           OR NVL(v_zone.all_zones_fare_usd, -1) <>
              expected.all_zones_fare_usd THEN
            RAISE_APPLICATION_ERROR(
                -20966, 'Fare-zone result differs at rank ' || v_rank
            );
        END IF;
    END LOOP;

    FETCH v_results INTO v_zone;

    IF v_results%FOUND OR v_rank <> 10 THEN
        RAISE_APPLICATION_ERROR(-20967, 'Expected ten fare-zone rows.');
    END IF;

    CLOSE v_results;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - All ten protected fare-zone rows match independent SQL'
    );

    ROLLBACK TO protected_report_values_test;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary account, mapping, roles and audit rows rolled back.'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO protected_report_values_test;
        RAISE;
END;
/