CREATE OR REPLACE PROCEDURE prc_forecast_february_week (
    p_run_id OUT NUMBER
)
AUTHID DEFINER
IS
    v_user_id        user_accounts.user_id%TYPE;
    v_zone_count     NUMBER;
    v_forecast_count NUMBER;
BEGIN
    SAVEPOINT february_forecast_start;

    -- Confirm the caller is an active Analyst.
    prc_require_session_role('ANALYST');

    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    SELECT COUNT(*)
    INTO v_zone_count
    FROM taxi_zones;

    IF v_zone_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20080, 'No taxi zones are available.');
    END IF;

    p_run_id := seq_prediction_runs.NEXTVAL;

    -- End dates are exclusive.
    -- The test dates identify the period to be evaluated later.
    INSERT INTO prediction_runs (
        run_id,
        model_name,
        model_version,
        training_start_date,
        training_end_date,
        test_start_date,
        test_end_date,
        run_status,
        created_by_user_id
    )
    VALUES (
        p_run_id,
        'THREE_WEEK_AVERAGE',
        '1.0',
        TIMESTAMP '2025-01-11 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        TIMESTAMP '2025-02-08 00:00:00',
        'RUNNING',
        v_user_id
    );

    INSERT INTO demand_forecasts (
        forecast_id,
        run_id,
        location_id,
        forecast_period_start,
        forecast_period_end,
        predicted_pickups
    )
    WITH daily_counts AS (
        -- Only the three weeks before the forecast period are used.
        SELECT
            pu_location_id AS location_id,
            TRUNC(pickup_datetime) AS pickup_day,
            COUNT(*) AS pickup_count
        FROM taxi_trips
        WHERE pickup_datetime >= TIMESTAMP '2025-01-11 00:00:00'
          AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
        GROUP BY
            pu_location_id,
            TRUNC(pickup_datetime)
    ),
    forecast_days AS (
        SELECT DATE '2025-02-01' + LEVEL - 1 AS pickup_day
        FROM dual
        CONNECT BY LEVEL <= 7
    )
    SELECT
        seq_demand_forecasts.NEXTVAL,
        p_run_id,
        z.location_id,
        CAST(d.pickup_day AS TIMESTAMP),
        CAST(d.pickup_day + 1 AS TIMESTAMP),
        ROUND(
            (
                NVL(w1.pickup_count, 0) +
                NVL(w2.pickup_count, 0) +
                NVL(w3.pickup_count, 0)
            ) / 3
        )
    FROM taxi_zones z
    CROSS JOIN forecast_days d
    LEFT JOIN daily_counts w1
      ON w1.location_id = z.location_id
     AND w1.pickup_day = d.pickup_day - 7
    LEFT JOIN daily_counts w2
      ON w2.location_id = z.location_id
     AND w2.pickup_day = d.pickup_day - 14
    LEFT JOIN daily_counts w3
      ON w3.location_id = z.location_id
     AND w3.pickup_day = d.pickup_day - 21;

    v_forecast_count := SQL%ROWCOUNT;

    IF v_forecast_count <> v_zone_count * 7 THEN
        RAISE_APPLICATION_ERROR(
            -20083,
            'Unexpected number of February forecast rows.'
        );
    END IF;

    UPDATE prediction_runs
    SET run_status = 'COMPLETED',
        run_completed_at = SYSTIMESTAMP
    WHERE run_id = p_run_id;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO february_forecast_start;
        RAISE;
END prc_forecast_february_week;
/

SHOW ERRORS PROCEDURE prc_forecast_february_week