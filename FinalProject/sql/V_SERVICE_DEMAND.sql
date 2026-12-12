--------------------------------------------------------
--  DDL for View V_SERVICE_DEMAND
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_SERVICE_DEMAND" ("SERVICE_NAME", "CATEGORY", "TOTAL_APPOINTMENTS", "COMPLETED") AS 
  SELECT sv.service_name, sv.category,
       COUNT(*) AS total_appointments,
       SUM(CASE WHEN a.status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed
FROM appointments a JOIN support_services sv ON sv.service_id = a.service_id
GROUP BY sv.service_name, sv.category
