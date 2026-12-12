--------------------------------------------------------
--  DDL for View V_AI_SERVICE_DEMAND
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_SERVICE_DEMAND" ("SERVICE_NAME", "CATEGORY", "TOTAL_APPOINTMENTS", "COMPLETED") AS 
  SELECT service_name, category, total_appointments, completed FROM v_service_demand

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_SERVICE_DEMAND"  IS 'Appointments and completed appointments per support service (demand per service)'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_SERVICE_DEMAND" TO "AI_READER"
