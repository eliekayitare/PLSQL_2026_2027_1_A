--------------------------------------------------------
--  DDL for View V_SERVICE_ATTENDANCE
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_SERVICE_ATTENDANCE" ("SERVICE_NAME", "TOTAL_APPOINTMENTS", "CANCELLED", "MISSED", "CANCELLED_PCT", "MISSED_PCT") AS 
  SELECT sv.service_name,
       COUNT(*) AS total_appointments,
       SUM(CASE WHEN a.status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled,
       SUM(CASE WHEN a.status = 'MISSED' THEN 1 ELSE 0 END) AS missed,
       ROUND(100 * SUM(CASE WHEN a.status = 'CANCELLED' THEN 1 ELSE 0 END) / COUNT(*), 1) AS cancelled_pct,
       ROUND(100 * SUM(CASE WHEN a.status = 'MISSED' THEN 1 ELSE 0 END) / COUNT(*), 1) AS missed_pct
FROM appointments a JOIN support_services sv ON sv.service_id = a.service_id
GROUP BY sv.service_name
