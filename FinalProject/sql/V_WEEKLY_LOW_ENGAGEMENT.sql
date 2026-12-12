--------------------------------------------------------
--  DDL for View V_WEEKLY_LOW_ENGAGEMENT
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_WEEKLY_LOW_ENGAGEMENT" ("MODULE_CODE", "PRESENTATION_CODE", "WEEK_NO", "ENROLLED", "LOW_ENGAGEMENT", "LOW_PCT") AS 
  SELECT mp.module_code, mp.presentation_code, n.wk AS week_no,
       COUNT(*) AS enrolled,
       SUM(CASE WHEN NVL(we.total_clicks, 0) < 10 THEN 1 ELSE 0 END) AS low_engagement,
       ROUND(100 * SUM(CASE WHEN NVL(we.total_clicks, 0) < 10 THEN 1 ELSE 0 END) / COUNT(*), 1) AS low_pct
FROM module_presentations mp
JOIN (SELECT LEVEL - 1 AS wk FROM dual CONNECT BY LEVEL <= 50) n ON n.wk * 7 < mp.length_days
JOIN enrollments e ON e.module_code = mp.module_code
                  AND e.presentation_code = mp.presentation_code
                  AND NVL(e.date_registration, 0) < (n.wk + 1) * 7
                  AND (e.date_unregistration IS NULL OR e.date_unregistration >= n.wk * 7)
LEFT JOIN weekly_engagement we ON we.enrollment_id = e.enrollment_id AND we.week_no = n.wk
GROUP BY mp.module_code, mp.presentation_code, n.wk
