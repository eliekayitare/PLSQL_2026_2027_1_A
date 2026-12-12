--------------------------------------------------------
--  DDL for Procedure RUN_FORECAST
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."RUN_FORECAST" AS
BEGIN
  DELETE FROM predictions WHERE metric = 'LOW_ENGAGEMENT_PCT';

  INSERT INTO predictions (module_code, presentation_code, target_week,
                           metric, method, predicted_value, actual_value)
  WITH f AS (
    SELECT module_code, presentation_code, week_no, low_pct AS actual,
           -- moving average of the previous 3 weeks
           AVG(low_pct) OVER (PARTITION BY module_code, presentation_code
                              ORDER BY week_no
                              ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING) AS ma3,
           -- regression line fitted on all earlier weeks
           REGR_SLOPE(low_pct, week_no) OVER (PARTITION BY module_code, presentation_code
                              ORDER BY week_no
                              ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS slope,
           REGR_INTERCEPT(low_pct, week_no) OVER (PARTITION BY module_code, presentation_code
                              ORDER BY week_no
                              ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS icpt
    FROM v_weekly_low_engagement
  )
  SELECT module_code, presentation_code, week_no, 'LOW_ENGAGEMENT_PCT',
         'MOVING_AVG', ROUND(ma3, 2), actual
  FROM f WHERE week_no >= 10 AND ma3 IS NOT NULL
  UNION ALL
  SELECT module_code, presentation_code, week_no, 'LOW_ENGAGEMENT_PCT',
         'LINEAR_REG',
         ROUND(GREATEST(0, LEAST(100, icpt + slope * week_no)), 2), actual
  FROM f WHERE week_no >= 10 AND slope IS NOT NULL;
  COMMIT;
END run_forecast;
