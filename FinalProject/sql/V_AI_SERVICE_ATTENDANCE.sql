--------------------------------------------------------
--  DDL for View V_AI_SERVICE_ATTENDANCE
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_SERVICE_ATTENDANCE" ("SERVICE_NAME", "TOTAL_APPOINTMENTS", "CANCELLED", "MISSED", "CANCELLED_PCT", "MISSED_PCT") AS 
  SELECT service_name, total_appointments, cancelled, missed, cancelled_pct, missed_pct FROM v_service_attendance

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_SERVICE_ATTENDANCE"  IS 'Cancelled and missed appointments per service, with percentages'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_SERVICE_ATTENDANCE" TO "AI_READER"
