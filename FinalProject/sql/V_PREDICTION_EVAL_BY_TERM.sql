--------------------------------------------------------
--  DDL for View V_PREDICTION_EVAL_BY_TERM
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_PREDICTION_EVAL_BY_TERM" ("TERM", "METHOD", "TEST_POINTS", "MAE") AS 
  SELECT SUBSTR(presentation_code, 5, 1) AS term, method, COUNT(*) AS test_points,
       ROUND(AVG(ABS(predicted_value - actual_value)), 2) AS mae
FROM predictions WHERE metric = 'LOW_ENGAGEMENT_PCT'
GROUP BY SUBSTR(presentation_code, 5, 1), method
