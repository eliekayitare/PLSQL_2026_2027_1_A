--------------------------------------------------------
--  DDL for View V_BOOKING_POPULARITY
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_BOOKING_POPULARITY" ("DAY_NUMBER", "DAY_NAME", "HOUR_OF_DAY", "BOOKINGS") AS 
  SELECT TRUNC(s.slot_start) - TRUNC(s.slot_start, 'IW') + 1 AS day_number,
       TO_CHAR(s.slot_start, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH') AS day_name,
       EXTRACT(HOUR FROM s.slot_start) AS hour_of_day,
       COUNT(*) AS bookings
FROM appointments a JOIN availability_slots s ON s.slot_id = a.slot_id
GROUP BY TRUNC(s.slot_start) - TRUNC(s.slot_start, 'IW') + 1,
         TO_CHAR(s.slot_start, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH'),
         EXTRACT(HOUR FROM s.slot_start)
