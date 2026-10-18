-- ===========================================
-- TASK A1: SQL query that lists every student who has at least one graded enrollment
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================

SELECT s.first_name || s.last_name AS Full_name, 
COUNT(e.score) AS Graded_courses, ROUND(AVG(e.score), 1) AS average_Score,
MAX(e.score) AS highest_score,
RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rankings
FROM students s
INNER JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rankings ASC
;

-- ===========================================
-- TASK A2: Using a numeric FOR loop over course_id 101 to 115
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
v_course_code courses.course_code%TYPE;
v_credits courses.credits%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER;
v_fill_rate NUMBER;
v_label VARCHAR2(50);
v_low_count NUMBER := 0;
v_mod_count NUMBER := 0;
v_high_count NUMBER := 0;
BEGIN
FOR i IN 101..115 LOOP
SELECT course_code, credits, max_students INTO v_course_code, v_credits, v_max_students FROM courses WHERE course_id = i;
SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = i;
v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
CASE
WHEN v_fill_rate < 20 THEN
v_label := 'Low Demand';
WHEN v_fill_rate < 50 THEN
v_label := 'Moderate Demand';
ELSE
v_label := 'High Demand';
END CASE;
DBMS_OUTPUT.PUT_LINE(v_course_code || ' | ' || v_credits || ' credits | ' || v_enrolled || ' enrolled | Fill: ' || v_fill_rate || '% | ' || v_label);
IF v_label = 'Low Demand' THEN
v_low_count := v_low_count + 1;
ELSIF v_label = 'Moderate Demand' THEN
v_mod_count := v_mod_count + 1;
ELSE 
v_high_count := v_high_count + 1;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_mod_count);
DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/



-- ===========================================
-- TASK: SQL%ROWCOUNT and SQL%FOUND
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
BEGIN
UPDATE enrollments
SET status = 'Completed'
WHERE score IS NOT NULL
AND course_id IN (
SELECT course_id
FROM courses
WHERE department = 'Mathematics'
);
IF SQL%FOUND THEN
DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
ELSE
DBMS_OUTPUT.PUT_LINE('No enrollments updated');
END IF;
ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK: SQL%NOTFOUND and SQL%ISOPEN
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
v_student_id NUMBER := 1050;
v_course_id NUMBER := 999;
BEGIN
DELETE FROM enrollments
WHERE student_id = v_student_id
AND course_id = v_course_id;
IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;
ROLLBACK;
END;
/
SET SERVEROUTPUT ON;
DECLARE
v_student_id NUMBER := 1050;
v_course_id NUMBER := 105;
BEGIN
DELETE FROM enrollments
WHERE student_id = v_student_id
AND course_id = v_course_id;
IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;
ROLLBACK;
END;
/
-- SQL%ISOPEN always returns FALSE because the SQL cursor is an 
-- implicit cursor that Oracle opens and closes automatically in 
-- the background for every query(SQL) statement, so by the time the
-- next line of code tries to check if it is open, Oracle has already closed it.

