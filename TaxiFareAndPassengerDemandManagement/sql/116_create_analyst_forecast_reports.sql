CREATE OR REPLACE PACKAGE pkg_analyst_forecast_reports
AUTHID DEFINER
AS
    PROCEDURE get_prediction_runs (
        p_results OUT SYS_REFCURSOR
    );

    PROCEDURE get_daily_totals (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    );

    PROCEDURE get_zone_forecasts (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    );
END pkg_analyst_forecast_reports;
/

SHOW ERRORS PACKAGE pkg_analyst_forecast_reports


CREATE OR REPLACE PACKAGE BODY pkg_analyst_forecast_reports
AS
    -- Check the caller and confirm that the requested run is complete.
    PROCEDURE require_completed_run (
        p_run_id IN NUMBER
    )
    IS
        v_count NUMBER;
    BEGIN
        prc_require_session_role('ANALYST');

        SELECT COUNT(*)
        INTO v_count
        FROM prediction_runs
        WHERE run_id = p_run_id
          AND run_status = 'COMPLETED';

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20087,
                'Prediction run does not exist or is not completed.'
            );
        END IF;
    END require_completed_run;


    PROCEDURE get_prediction_runs (
        p_results OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        OPEN p_results FOR
            SELECT
                run_id,
                model_name,
                model_version,
                training_start_date,
                training_end_date,
                test_start_date,
                test_end_date,
                run_status,
                mae,
                rmse,
                created_by_user_id
            FROM prediction_runs
            ORDER BY run_id;
    END get_prediction_runs;


    PROCEDURE get_daily_totals (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        require_completed_run(p_run_id);

        OPEN p_results FOR
            SELECT
                TRUNC(f.forecast_period_start) AS forecast_day,
                COUNT(*) AS zone_count,
                SUM(f.predicted_pickups) AS predicted_pickups
            FROM demand_forecasts f
            WHERE f.run_id = p_run_id
            GROUP BY TRUNC(f.forecast_period_start)
            ORDER BY forecast_day;
    END get_daily_totals;


    PROCEDURE get_zone_forecasts (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        require_completed_run(p_run_id);

        OPEN p_results FOR
            SELECT
                z.location_id,
                z.borough,
                z.zone_name,
                f.forecast_period_start,
                f.forecast_period_end,
                f.predicted_pickups
            FROM demand_forecasts f
            JOIN taxi_zones z ON z.location_id = f.location_id
            WHERE f.run_id = p_run_id
            ORDER BY f.forecast_period_start, z.location_id;
    END get_zone_forecasts;
END pkg_analyst_forecast_reports;
/

SHOW ERRORS PACKAGE BODY pkg_analyst_forecast_reports