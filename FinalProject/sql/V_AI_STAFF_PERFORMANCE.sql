--------------------------------------------------------
--  DDL for View V_AI_STAFF_PERFORMANCE
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_STAFF_PERFORMANCE" ("STAFF_NAME", "STAFF_ROLE", "TOTAL_APPOINTMENTS", "COMPLETED", "COMPLETION_PCT") AS 
  SELECT staff_name, staff_role, total_appointments, completed, completion_pct FROM v_staff_performance

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_STAFF_PERFORMANCE"  IS 'Appointments and completed appointments per staff member, with completion rate'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_STAFF_PERFORMANCE" TO "AI_READER"
