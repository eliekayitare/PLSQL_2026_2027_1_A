--------------------------------------------------------
--  DDL for View V_AI_MONTHLY_STATUS
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_MONTHLY_STATUS" ("MONTH_LABEL", "COMPLETED", "PENDING", "CANCELLED", "MISSED") AS 
  SELECT month_label, completed, pending, cancelled, missed FROM v_monthly_status

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_MONTHLY_STATUS"  IS 'Appointments per month: completed, pending, cancelled, missed'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_MONTHLY_STATUS" TO "AI_READER"
