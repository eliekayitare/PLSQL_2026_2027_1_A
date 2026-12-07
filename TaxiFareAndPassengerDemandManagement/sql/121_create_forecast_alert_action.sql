-- Prevent duplicate rule/forecast alerts while allowing alerts
-- that are not associated with a forecast.
CREATE UNIQUE INDEX uq_alert_rule_forecast
ON alerts (
    CASE WHEN forecast_id IS NOT NULL THEN rule_id END,
    CASE WHEN forecast_id IS NOT NULL THEN forecast_id END
);


-- Apply active daily forecast rules to one prediction run.
-- This internal procedure will be called by the trigger.
CREATE OR REPLACE PROCEDURE prc_apply_forecast_alert_rules (
    p_run_id IN NUMBER
)
AUTHID DEFINER
IS
BEGIN
    INSERT INTO alerts (
        alert_id,
        rule_id,
        location_id,
        forecast_id,
        alert_message,
        alert_level,
        alert_status
    )
    SELECT
        seq_alerts.NEXTVAL,
        r.rule_id,
        f.location_id,
        f.forecast_id,
        SUBSTR(
            r.rule_name ||
            ': predicted ' || TO_CHAR(f.predicted_pickups) ||
            ' pickups for location ' || TO_CHAR(f.location_id) ||
            ' on ' || TO_CHAR(f.forecast_period_start, 'YYYY-MM-DD') ||
            ' (rule ' || r.comparison_operator || ' ' ||
            TO_CHAR(r.threshold_value) || ').',
            1,
            500
        ),
        'HIGH',
        'NEW'
    FROM demand_forecasts f
    JOIN alert_rules r
      ON r.metric_name = 'FORECAST_DAILY_PICKUPS'
     AND r.is_active = 'Y'
     AND (r.location_id IS NULL OR r.location_id = f.location_id)
     AND (r.window_minutes IS NULL OR r.window_minutes = 1440)
    WHERE f.run_id = p_run_id
      AND f.forecast_period_end =
          f.forecast_period_start + INTERVAL '1' DAY
      AND (
          (r.comparison_operator = '>'  AND f.predicted_pickups >  r.threshold_value)
          OR
          (r.comparison_operator = '>=' AND f.predicted_pickups >= r.threshold_value)
          OR
          (r.comparison_operator = '<'  AND f.predicted_pickups <  r.threshold_value)
          OR
          (r.comparison_operator = '<=' AND f.predicted_pickups <= r.threshold_value)
          OR
          (r.comparison_operator = '='  AND f.predicted_pickups =  r.threshold_value)
      )
      AND NOT EXISTS (
          SELECT 1
          FROM alerts a
          WHERE a.rule_id = r.rule_id
            AND a.forecast_id = f.forecast_id
      );
END prc_apply_forecast_alert_rules;
/

SHOW ERRORS PROCEDURE prc_apply_forecast_alert_rules


-- Apply the rules when a prediction run becomes completed.
CREATE OR REPLACE TRIGGER trg_forecast_completion_alerts
AFTER UPDATE OF run_status ON prediction_runs
FOR EACH ROW
WHEN (
    NEW.run_status = 'COMPLETED'
    AND OLD.run_status <> 'COMPLETED'
)
BEGIN
    prc_apply_forecast_alert_rules(:NEW.run_id);
END trg_forecast_completion_alerts;
/

SHOW ERRORS TRIGGER trg_forecast_completion_alerts