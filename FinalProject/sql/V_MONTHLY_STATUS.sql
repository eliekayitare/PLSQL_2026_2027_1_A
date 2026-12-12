--------------------------------------------------------
--  DDL for View V_MONTHLY_STATUS
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_MONTHLY_STATUS" ("MONTH_LABEL", "COMPLETED", "PENDING", "CANCELLED", "MISSED") AS 
  SELECT TO_CHAR(s.slot_start, 'YYYY-MM') AS month_label,
       SUM(CASE WHEN a.status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
       SUM(CASE WHEN a.status = 'BOOKED'    THEN 1 ELSE 0 END) AS pending,
       SUM(CASE WHEN a.status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled,
       SUM(CASE WHEN a.status = 'MISSED'    THEN 1 ELSE 0 END) AS missed
FROM appointments a JOIN availability_slots s ON s.slot_id = a.slot_id
GROUP BY TO_CHAR(s.slot_start, 'YYYY-MM')
