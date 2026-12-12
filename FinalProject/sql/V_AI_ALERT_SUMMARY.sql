--------------------------------------------------------
--  DDL for View V_AI_ALERT_SUMMARY
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_ALERT_SUMMARY" ("ALERT_TYPE", "STATUS", "ALERTS") AS 
  SELECT alert_type, status, COUNT(*) AS alerts FROM support_alerts GROUP BY alert_type, status

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_ALERT_SUMMARY"  IS 'Number of support alerts by type (LOW_SCORE, LOW_ENGAGEMENT) and status'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_ALERT_SUMMARY" TO "AI_READER"
