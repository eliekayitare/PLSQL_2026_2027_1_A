--------------------------------------------------------
--  DDL for View V_AI_RISK_LEVELS
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_AI_RISK_LEVELS" ("RISK_LEVEL", "STUDENTS", "WITHDRAWN_OR_FAILED") AS 
  SELECT risk_level, COUNT(*) AS students,
       SUM(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END) AS withdrawn_or_failed
FROM v_student_risk GROUP BY risk_level

   COMMENT ON TABLE "STUDENT_SUPPORT"."V_AI_RISK_LEVELS"  IS 'Number of students per risk level and how many withdrew or failed'
  GRANT SELECT ON "STUDENT_SUPPORT"."V_AI_RISK_LEVELS" TO "AI_READER"
