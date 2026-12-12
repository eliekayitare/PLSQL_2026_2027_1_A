--------------------------------------------------------
--  DDL for View V_STAFF_PERFORMANCE
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_STAFF_PERFORMANCE" ("STAFF_ID", "STAFF_NAME", "STAFF_ROLE", "TOTAL_APPOINTMENTS", "COMPLETED", "COMPLETION_PCT") AS 
  SELECT u.user_id AS staff_id, u.full_name AS staff_name, r.role_name AS staff_role,
       COUNT(*) AS total_appointments,
       SUM(CASE WHEN a.status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
       ROUND(100 * SUM(CASE WHEN a.status = 'COMPLETED' THEN 1 ELSE 0 END) / COUNT(*), 1) AS completion_pct
FROM appointments a
JOIN users u ON u.user_id = a.staff_user_id
JOIN roles r ON r.role_id = u.role_id
GROUP BY u.user_id, u.full_name, r.role_name
