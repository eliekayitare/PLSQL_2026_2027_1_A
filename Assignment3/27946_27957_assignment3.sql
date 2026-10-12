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



-- ===========================================
-- TASK B1: Implicit Cursor - SQL%ROWCOUNT and SQL%FOUND
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- One UPDATE marks every graded enrollment in a Mathematics course as 'Completed'.
-- The course IDs come from a subquery on COURSES.department, so none are typed in.
-- Oracle runs the UPDATE through an implicit cursor, so right after it:
--   SQL%FOUND is TRUE if at least one row was changed,
--   SQL%ROWCOUNT is the number of rows changed.
-- ROLLBACK undoes the change. COMMIT would have saved it permanently,
-- and the other tasks would then see 'Completed' instead of 'Active'.
BEGIN
UPDATE enrollments
SET status = 'Completed'
WHERE score IS NOT NULL
AND course_id IN (SELECT course_id
FROM courses
WHERE department = 'Mathematics');

IF SQL%FOUND THEN
DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
ELSE
DBMS_OUTPUT.PUT_LINE('No enrollments updated');
END IF;

ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back');
EXCEPTION
WHEN OTHERS THEN
ROLLBACK;
RAISE;
END;
/


-- ===========================================
-- TASK B2 (run 1): Implicit Cursor - SQL%NOTFOUND (student 1050, course 999)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- The DELETE removes the enrollment that matches BOTH the student and the course.
-- SQL%NOTFOUND is TRUE when the DELETE removed nothing. Course 999 does not exist,
-- so this run should print the "No enrollment found" message.
-- Why SQL%ISOPEN is always FALSE: Oracle opens the implicit cursor for the DELETE
-- and closes it automatically as soon as the statement finishes, so by the time
-- we can check it, it is already closed.
-- ROLLBACK undoes the delete. COMMIT would have removed the enrollment for good.
DECLARE
v_student_id enrollments.student_id%TYPE := 1050;
v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
DELETE FROM enrollments
WHERE student_id = v_student_id
AND course_id  = v_course_id;

IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;

ROLLBACK;
END;
/


-- ===========================================
-- TASK B2 (run 2): Implicit Cursor - SQL%NOTFOUND (student 1050, course 105)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- Same block, but student 1050 really is enrolled in course 105,
-- so the DELETE removes one row, SQL%NOTFOUND is FALSE and we print 'Enrollment removed'.
-- ROLLBACK puts the enrollment back so the other tasks still see 75 enrollments.
DECLARE
v_student_id enrollments.student_id%TYPE := 1050;
v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
DELETE FROM enrollments
WHERE student_id = v_student_id
AND course_id  = v_course_id;

IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;

ROLLBACK;
END;
/
