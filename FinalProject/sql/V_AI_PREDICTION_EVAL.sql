--------------------------------------------------------
--  DDL for View V_AI_PREDICTION_EVAL
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_PREDICTION_EVAL" ("METHOD", "TEST_POINTS", "MAE", "RMSE") AS 
  SELECT method, test_points, mae, rmse FROM v_prediction_eval

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_PREDICTION_EVAL"  IS 'Forecast error (MAE, RMSE) of the two forecasting methods on the same test period'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_PREDICTION_EVAL" TO "AI_READER"
