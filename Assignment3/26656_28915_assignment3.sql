SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1: SQL Recap - High Achievers Ranked
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: joins STUDENTS to ENROLLMENTS, keeps only graded enrollments
-- (score IS NOT NULL), groups per student to get graded-course count,
-- average and highest score, filters to average >= 85 with HAVING, and adds
-- RANK() OVER (ORDER BY average score DESC) as a window function so ties
-- share a rank.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id)             AS graded_courses,
       ROUND(AVG(e.score), 1)             AS avg_score,
       MAX(e.score)                       AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;


