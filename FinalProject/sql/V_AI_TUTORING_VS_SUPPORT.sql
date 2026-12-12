--------------------------------------------------------
--  DDL for View V_AI_TUTORING_VS_SUPPORT
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_TUTORING_VS_SUPPORT" ("SESSION_TYPE", "BOOKINGS", "DISTINCT_STUDENTS") AS 
  SELECT session_type, bookings, distinct_students FROM v_tutoring_vs_support

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_TUTORING_VS_SUPPORT"  IS 'Bookings and distinct students for tutoring versus general support'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_TUTORING_VS_SUPPORT" TO "AI_READER"
