--------------------------------------------------------
--  DDL for View V_MODULE_RISK
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_MODULE_RISK" ("MODULE_CODE", "PRESENTATION_CODE", "ENROLLED", "WITHDRAWN", "FAILED", "WITHDRAWN_PCT", "FAILED_PCT", "AVG_SCORE") AS 
  SELECT e.module_code, e.presentation_code,
       COUNT(*) AS enrolled,
       SUM(CASE WHEN e.final_result = 'Withdrawn' THEN 1 ELSE 0 END) AS withdrawn,
       SUM(CASE WHEN e.final_result = 'Fail' THEN 1 ELSE 0 END) AS failed,
       ROUND(100 * SUM(CASE WHEN e.final_result = 'Withdrawn' THEN 1 ELSE 0 END) / COUNT(*), 1) AS withdrawn_pct,
       ROUND(100 * SUM(CASE WHEN e.final_result = 'Fail' THEN 1 ELSE 0 END) / COUNT(*), 1) AS failed_pct,
       s.avg_score
FROM enrollments e
LEFT JOIN (SELECT a.module_code, a.presentation_code, ROUND(AVG(sa.score), 1) AS avg_score
           FROM student_assessments sa JOIN assessments a ON a.assessment_id = sa.assessment_id
           GROUP BY a.module_code, a.presentation_code) s
       ON s.module_code = e.module_code AND s.presentation_code = e.presentation_code
GROUP BY e.module_code, e.presentation_code, s.avg_score
