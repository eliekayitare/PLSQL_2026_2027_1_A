--------------------------------------------------------
--  DDL for View V_AI_MODULE_RISK
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_MODULE_RISK" ("MODULE_CODE", "PRESENTATION_CODE", "ENROLLED", "WITHDRAWN", "FAILED", "WITHDRAWN_PCT", "FAILED_PCT", "AVG_SCORE") AS 
  SELECT module_code, presentation_code, enrolled, withdrawn, failed, withdrawn_pct, failed_pct, avg_score FROM v_module_risk

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_MODULE_RISK"  IS 'Per module presentation: enrolled, withdrawn, failed, rates and average score (real OULAD data)'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_MODULE_RISK" TO "AI_READER"
