--------------------------------------------------------
--  DDL for View V_TUTORING_VS_SUPPORT
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_TUTORING_VS_SUPPORT" ("SESSION_TYPE", "BOOKINGS", "DISTINCT_STUDENTS") AS 
  SELECT CASE WHEN sv.category = 'ACADEMIC' THEN 'Tutoring' ELSE 'General support' END AS session_type,
       COUNT(*) AS bookings,
       COUNT(DISTINCT a.student_id) AS distinct_students
FROM appointments a JOIN support_services sv ON sv.service_id = a.service_id
GROUP BY CASE WHEN sv.category = 'ACADEMIC' THEN 'Tutoring' ELSE 'General support' END
