--------------------------------------------------------
--  DDL for View V_AI_BOOKING_POPULARITY
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_BOOKING_POPULARITY" ("DAY_NUMBER", "DAY_NAME", "HOUR_OF_DAY", "BOOKINGS") AS 
  SELECT day_number, day_name, hour_of_day, bookings FROM v_booking_popularity

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_BOOKING_POPULARITY"  IS 'Number of bookings by day of week and hour of day'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_BOOKING_POPULARITY" TO "AI_READER"
