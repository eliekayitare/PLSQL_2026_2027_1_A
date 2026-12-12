--------------------------------------------------------
--  DDL for View V_FORECAST_BACKTEST
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_FORECAST_BACKTEST" ("MODULE_CODE", "PRESENTATION_CODE", "TARGET_WEEK", "ENROLLED_NEXT", "ACTUAL_NEXT", "MA3_FORECAST", "LR8_FORECAST") AS 
  WITH s AS (
  SELECT module_code, presentation_code, week_no, enrolled, low_pct,
         MAX(week_no) OVER (PARTITION BY module_code, presentation_code) AS last_wk
  FROM v_weekly_low_engagement
),
f AS (
  SELECT module_code, presentation_code, week_no, low_pct,
         LEAD(low_pct)  OVER (PARTITION BY module_code, presentation_code ORDER BY week_no) AS actual_next,
         LEAD(enrolled) OVER (PARTITION BY module_code, presentation_code ORDER BY week_no) AS enrolled_next,
         AVG(low_pct) OVER (PARTITION BY module_code, presentation_code ORDER BY week_no
                            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS ma3,
         REGR_INTERCEPT(low_pct, week_no) OVER (PARTITION BY module_code, presentation_code ORDER BY week_no
                            ROWS BETWEEN 7 PRECEDING AND CURRENT ROW)
         + REGR_SLOPE(low_pct, week_no) OVER (PARTITION BY module_code, presentation_code ORDER BY week_no
                            ROWS BETWEEN 7 PRECEDING AND CURRENT ROW) * (week_no + 1) AS lr8,
         COUNT(*) OVER (PARTITION BY module_code, presentation_code ORDER BY week_no
                            ROWS BETWEEN 7 PRECEDING AND CURRENT ROW) AS n,
         last_wk
  FROM s
)
SELECT module_code, presentation_code, week_no + 1 AS target_week,
       enrolled_next, actual_next,
       ROUND(ma3, 1) AS ma3_forecast,
       ROUND(GREATEST(0, LEAST(100, lr8)), 1) AS lr8_forecast
FROM f
WHERE n = 8 AND actual_next IS NOT NULL AND week_no + 1 <= last_wk - 4
