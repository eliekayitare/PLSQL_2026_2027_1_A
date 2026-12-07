CREATE OR REPLACE PACKAGE pkg_operator_alerts
AUTHID DEFINER
AS
    PROCEDURE get_forecast_alerts (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    );

    PROCEDURE set_alert_status (
        p_alert_id IN NUMBER,
        p_status   IN VARCHAR2
    );
END pkg_operator_alerts;
/

SHOW ERRORS PACKAGE pkg_operator_alerts


CREATE OR REPLACE PACKAGE BODY pkg_operator_alerts
AS
    PROCEDURE get_forecast_alerts (
        p_run_id  IN NUMBER,
        p_results OUT SYS_REFCURSOR
    )
    IS
        v_count NUMBER;
    BEGIN
        prc_require_session_role('OPERATOR');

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

        OPEN p_results FOR
            SELECT
                a.alert_id,
                z.location_id,
                z.borough,
                z.zone_name,
                f.forecast_period_start,
                f.predicted_pickups,
                r.comparison_operator,
                r.threshold_value,
                a.alert_level,
                a.alert_status,
                a.alert_message,
                a.acknowledged_by_user_id,
                a.acknowledged_at,
                a.resolved_at
            FROM alerts a
            JOIN alert_rules r ON r.rule_id = a.rule_id
            JOIN taxi_zones z ON z.location_id = a.location_id
            JOIN demand_forecasts f ON f.forecast_id = a.forecast_id
            WHERE f.run_id = p_run_id
            ORDER BY
                f.forecast_period_start,
                f.predicted_pickups DESC,
                a.alert_id;
    END get_forecast_alerts;


    PROCEDURE set_alert_status (
        p_alert_id IN NUMBER,
        p_status   IN VARCHAR2
    )
    IS
        v_status alerts.alert_status%TYPE;
    BEGIN
        prc_require_session_role('OPERATOR');

        IF TRIM(p_status) IS NULL
           OR UPPER(TRIM(p_status)) NOT IN ('NEW', 'ACKNOWLEDGED', 'RESOLVED') THEN
            RAISE_APPLICATION_ERROR(
                -20130,
                'Alert status must be NEW, ACKNOWLEDGED or RESOLVED.'
            );
        END IF;

        v_status := UPPER(TRIM(p_status));

        UPDATE alerts
        SET alert_status = v_status
        WHERE alert_id = p_alert_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20131,
                'The requested alert does not exist.'
            );
        END IF;
    END set_alert_status;
END pkg_operator_alerts;
/

SHOW ERRORS PACKAGE BODY pkg_operator_alerts