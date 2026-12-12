--------------------------------------------------------
--  DDL for View V_PREDICTION_EVAL
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_PREDICTION_EVAL" ("METHOD", "TEST_POINTS", "MAE", "RMSE") AS 
  SELECT method, COUNT(*) AS test_points,
       ROUND(AVG(ABS(predicted_value - actual_value)), 2) AS mae,
       ROUND(SQRT(AVG(POWER(predicted_value - actual_value, 2))), 2) AS rmse
FROM predictions WHERE metric = 'LOW_ENGAGEMENT_PCT'
GROUP BY method
