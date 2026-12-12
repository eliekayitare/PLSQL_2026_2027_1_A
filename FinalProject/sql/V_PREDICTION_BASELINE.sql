--------------------------------------------------------
--  DDL for View V_PREDICTION_BASELINE
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_PREDICTION_BASELINE" ("METHOD", "TEST_POINTS", "MAE") AS 
  SELECT 'NAIVE_LAST_WEEK' AS method, COUNT(*) AS test_points,
       ROUND(AVG(ABS(low_pct - prev)), 2) AS mae
FROM (SELECT week_no, low_pct,
             LAG(low_pct) OVER (PARTITION BY module_code, presentation_code
                                ORDER BY week_no) AS prev
      FROM v_weekly_low_engagement)
WHERE week_no >= 10 AND prev IS NOT NULL
