-- Views used by the charts notebook (analytics_charts.ipynb).
-- Run once as STUDENT_SUPPORT. Same logic as the queries in report section 11.2 and 12.

CREATE OR REPLACE VIEW v_finding_engagement AS
WITH w AS (
  SELECT e.enrollment_id, e.final_result,
         SUM(CASE WHEN NVL(we.total_clicks, 0) < 10 THEN 1 ELSE 0 END) AS low_weeks
  FROM enrollments e
  JOIN (SELECT LEVEL - 1 AS wk FROM dual CONNECT BY LEVEL <= 8) n ON 1 = 1
  LEFT JOIN weekly_engagement we
         ON we.enrollment_id = e.enrollment_id AND we.week_no = n.wk
  WHERE e.date_unregistration IS NULL OR e.date_unregistration >= 56
  GROUP BY e.enrollment_id, e.final_result
)
SELECT low_weeks, COUNT(*) AS students,
       ROUND(100 * AVG(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END), 1) AS withdrawn_or_failed_pct
FROM w
GROUP BY low_weeks;

CREATE OR REPLACE VIEW v_finding_score AS
WITH s AS (
  SELECT e.enrollment_id, e.final_result, MIN(sa.score) AS min_score
  FROM enrollments e
  JOIN assessments a ON a.module_code = e.module_code
                    AND a.presentation_code = e.presentation_code
  JOIN student_assessments sa ON sa.assessment_id = a.assessment_id
                             AND sa.student_id = e.student_id
  GROUP BY e.enrollment_id, e.final_result
)
SELECT CASE WHEN min_score < 40 THEN 'Scored below 40 at least once'
            ELSE 'Never below 40' END AS grp,
       COUNT(*) AS students,
       ROUND(100 * AVG(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END), 1) AS withdrawn_or_failed_pct
FROM s
GROUP BY CASE WHEN min_score < 40 THEN 'Scored below 40 at least once'
              ELSE 'Never below 40' END;

CREATE OR REPLACE VIEW v_risk_summary AS
SELECT risk_level,
       COUNT(*) AS students,
       SUM(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END) AS withdrawn_or_failed,
       ROUND(100 * AVG(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END), 1) AS observed_pct
FROM v_student_risk
GROUP BY risk_level;

-- Check them (expected: 9 rows, 2 rows, 4 rows):
SELECT * FROM v_finding_engagement ORDER BY low_weeks;
SELECT * FROM v_finding_score;
SELECT * FROM v_risk_summary;
