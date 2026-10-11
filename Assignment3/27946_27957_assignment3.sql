-- ============================================================
-- Database Development with PL/SQL - Assignment 3
-- Cursors and Advanced Data Processing (Group Assignment)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- Schema: lecturer user
-- ============================================================

SET SERVEROUTPUT ON


-- ===========================================
-- TASK A1: SQL Recap - Top Students by Average Score
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- Only graded enrollments count, so score IS NOT NULL goes in WHERE (before grouping).
-- COUNT(e.score), AVG and MAX are worked out per student with GROUP BY.
-- The "average 85 or above" rule is on a group total, so it goes in HAVING.
-- RANK() OVER (ORDER BY AVG(e.score) DESC) numbers the students from the best average;
-- students with the same average get the same rank and the next number is skipped.
SELECT s.first_name || ' ' || s.last_name AS full_name,
COUNT(e.score) AS graded_courses,
ROUND(AVG(e.score), 1) AS average_score,
MAX(e.score) AS highest_score,
RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank, full_name;


-- ===========================================
-- TASK A2: PL/SQL Recap - Course Demand (no cursors)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- A numeric FOR loop goes through course IDs 101 to 115.
-- Each turn uses SELECT INTO (one row only) to get the course details,
-- and a second SELECT INTO to count its enrollments.
-- The fill rate is enrolled / max_students * 100, rounded to 1 decimal place.
-- A CASE gives the demand label, and IF statements add 1 to that label's counter.
DECLARE
v_code courses.course_code%TYPE;
v_credits courses.credits%TYPE;
v_max courses.max_students%TYPE;
v_enrolled NUMBER;
v_fill NUMBER;
v_label VARCHAR2(20);
v_low NUMBER := 0;
v_moderate NUMBER := 0;
v_high NUMBER := 0;
BEGIN
FOR i IN 101 .. 115 LOOP
SELECT course_code, credits, max_students
INTO v_code, v_credits, v_max
FROM courses
WHERE course_id = i;

SELECT COUNT(*)
INTO v_enrolled
FROM enrollments
WHERE course_id = i;

v_fill := ROUND(v_enrolled / v_max * 100, 1);

v_label := CASE
WHEN v_fill < 20 THEN 'Low Demand'
WHEN v_fill < 50 THEN 'Moderate Demand'
ELSE 'High Demand'
END;

IF v_label = 'Low Demand' THEN
v_low := v_low + 1;
ELSIF v_label = 'Moderate Demand' THEN
v_moderate := v_moderate + 1;
ELSE
v_high := v_high + 1;
END IF;

DBMS_OUTPUT.PUT_LINE(RPAD(v_code, 8) || ' | ' || v_credits || ' credits | ' ||
LPAD(v_enrolled, 2) || ' enrolled | ' ||
LPAD(TO_CHAR(v_fill, 'FM990.0'), 5) || '% | ' || v_label);
END LOOP;

DBMS_OUTPUT.PUT_LINE('-----------------------------------');
DBMS_OUTPUT.PUT_LINE('Low Demand: '      || v_low);
DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate);
DBMS_OUTPUT.PUT_LINE('High Demand: '     || v_high);
END;
/
