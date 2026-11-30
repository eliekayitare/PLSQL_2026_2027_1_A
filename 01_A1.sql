SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK A1: SQL - students with an average score of 85 or more
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- Only graded enrollments (score IS NOT NULL) are counted. The average is
-- rounded to 1 decimal and the filter and the RANK use the same rounded value,
-- so what is displayed is what was filtered and ranked.
SELECT s.first_name || ' ' || s.last_name            AS student_name,
       COUNT(e.score)                                AS graded_courses,
       ROUND(AVG(e.score), 1)                        AS avg_score,
       MAX(e.score)                                  AS highest_score,
       RANK() OVER (ORDER BY ROUND(AVG(e.score), 1) DESC) AS rank_no
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING ROUND(AVG(e.score), 1) >= 85
ORDER BY rank_no, student_name;
