CREATE OR REPLACE PROCEDURE prc_compare_january_forecasts (
    p_previous_run_id OUT NUMBER,
    p_average_run_id  OUT NUMBER
)
AUTHID DEFINER
IS
    v_user_id          user_accounts.user_id%TYPE;
    v_zone_count       NUMBER;
    v_forecast_count   NUMBER;
    v_completed_runs   NUMBER;
BEGIN
    SAVEPOINT forecast_comparison_start;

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

    p_previous_run_id := seq_prediction_runs.NEXTVAL;
    p_average_run_id := seq_prediction_runs.NEXTVAL;

    -- Create the two historical comparison runs.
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
        p_previous_run_id,
        'PREVIOUS_WEEK',
        '1.0',
        TIMESTAMP '2025-01-04 00:00:00',
        TIMESTAMP '2025-01-25 00:00:00',
        TIMESTAMP '2025-01-25 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        'RUNNING',
        v_user_id
    );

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
        p_average_run_id,
        'THREE_WEEK_AVERAGE',
        '1.0',
        TIMESTAMP '2025-01-04 00:00:00',
        TIMESTAMP '2025-01-25 00:00:00',
        TIMESTAMP '2025-01-25 00:00:00',
        TIMESTAMP '2025-02-01 00:00:00',
        'RUNNING',
        v_user_id
    );

    -- Generate both methods' forecasts using training dates only.
    INSERT INTO demand_forecasts (
        forecast_id,
        run_id,
        location_id,
        forecast_period_start,
        forecast_period_end,
        predicted_pickups
    )
    WITH daily_counts AS (
        SELECT
            pu_location_id AS location_id,
            TRUNC(pickup_datetime) AS pickup_day,
            COUNT(*) AS pickup_count
        FROM taxi_trips
        WHERE pickup_datetime >= TIMESTAMP '2025-01-04 00:00:00'
          AND pickup_datetime <  TIMESTAMP '2025-01-25 00:00:00'
        GROUP BY
            pu_location_id,
            TRUNC(pickup_datetime)
    ),
    test_days AS (
        SELECT DATE '2025-01-25' + LEVEL - 1 AS pickup_day
        FROM dual
        CONNECT BY LEVEL <= 7
    ),
    methods AS (
        SELECT 1 AS method_number FROM dual
        UNION ALL
        SELECT 2 AS method_number FROM dual
    )
    SELECT
        seq_demand_forecasts.NEXTVAL,
        CASE m.method_number
            WHEN 1 THEN p_previous_run_id
            ELSE p_average_run_id
        END,
        z.location_id,
        CAST(d.pickup_day AS TIMESTAMP),
        CAST(d.pickup_day + 1 AS TIMESTAMP),
        CASE m.method_number
            WHEN 1 THEN NVL(w1.pickup_count, 0)
            ELSE ROUND(
                (
                    NVL(w1.pickup_count, 0) +
                    NVL(w2.pickup_count, 0) +
                    NVL(w3.pickup_count, 0)
                ) / 3
            )
        END
    FROM taxi_zones z
    CROSS JOIN test_days d
    CROSS JOIN methods m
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

    IF v_forecast_count <> v_zone_count * 7 * 2 THEN
        RAISE_APPLICATION_ERROR(
            -20081,
            'Unexpected number of historical forecast rows.'
        );
    END IF;

    -- Compare stored forecasts with actual test-period pickups.
    MERGE INTO prediction_runs r
    USING (
        SELECT
            f.run_id,
            ROUND(
                AVG(ABS(f.predicted_pickups - NVL(a.actual_pickups, 0))),
                4
            ) AS mae,
            ROUND(
                SQRT(AVG(POWER(
                    f.predicted_pickups - NVL(a.actual_pickups, 0), 2
                ))),
                4
            ) AS rmse
        FROM demand_forecasts f
        LEFT JOIN (
            SELECT
                pu_location_id AS location_id,
                TRUNC(pickup_datetime) AS pickup_day,
                COUNT(*) AS actual_pickups
            FROM taxi_trips
            WHERE pickup_datetime >= TIMESTAMP '2025-01-25 00:00:00'
              AND pickup_datetime <  TIMESTAMP '2025-02-01 00:00:00'
            GROUP BY
                pu_location_id,
                TRUNC(pickup_datetime)
        ) a
          ON a.location_id = f.location_id
         AND a.pickup_day = CAST(f.forecast_period_start AS DATE)
        WHERE f.run_id IN (p_previous_run_id, p_average_run_id)
        GROUP BY f.run_id
    ) scores
    ON (r.run_id = scores.run_id)
    WHEN MATCHED THEN UPDATE SET
        r.mae = scores.mae,
        r.rmse = scores.rmse,
        r.run_status = 'COMPLETED',
        r.run_completed_at = SYSTIMESTAMP;

    v_completed_runs := SQL%ROWCOUNT;

    IF v_completed_runs <> 2 THEN
        RAISE_APPLICATION_ERROR(
            -20082,
            'Both prediction runs were not scored.'
        );
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO forecast_comparison_start;
        RAISE;
END prc_compare_january_forecasts;
/

SHOW ERRORS PROCEDURE prc_compare_january_forecasts