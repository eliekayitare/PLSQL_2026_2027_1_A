--------------------------------------------------------
--  DDL for View V_STUDENT_RISK
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_STUDENT_RISK" ("ENROLLMENT_ID", "STUDENT_ID", "MODULE_CODE", "PRESENTATION_CODE", "FINAL_RESULT", "LOW_WEEKS", "RISK_LEVEL") AS 
  WITH w AS (
  SELECT e.enrollment_id, e.student_id, e.module_code, e.presentation_code, e.final_result,
         SUM(CASE WHEN NVL(we.total_clicks, 0) < 10 THEN 1 ELSE 0 END) AS low_weeks
  FROM enrollments e
  JOIN (SELECT LEVEL - 1 AS wk FROM dual CONNECT BY LEVEL <= 8) n ON 1 = 1
  LEFT JOIN weekly_engagement we
         ON we.enrollment_id = e.enrollment_id AND we.week_no = n.wk
  WHERE e.date_unregistration IS NULL OR e.date_unregistration >= 56
  GROUP BY e.enrollment_id, e.student_id, e.module_code, e.presentation_code, e.final_result
)
SELECT w."ENROLLMENT_ID",w."STUDENT_ID",w."MODULE_CODE",w."PRESENTATION_CODE",w."FINAL_RESULT",w."LOW_WEEKS",
       CASE WHEN low_weeks >= 6 THEN 'CRITICAL'
            WHEN low_weeks >= 4 THEN 'HIGH'
            WHEN low_weeks >= 2 THEN 'MEDIUM'
            ELSE 'LOW' END AS risk_level
FROM w
