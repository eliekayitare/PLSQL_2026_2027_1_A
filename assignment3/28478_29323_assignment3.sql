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


-- ===========================================
-- TASK: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_cohort IS
SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
FROM students
WHERE enrollment_date = DATE '2024-09-01'
ORDER BY gpa DESC;
v_rec c_cohort%ROWTYPE;
v_count NUMBER := 0;
v_total_gpa NUMBER := 0;
v_avg_gpa NUMBER;
BEGIN
OPEN c_cohort;
LOOP
FETCH c_cohort INTO v_rec;
EXIT WHEN c_cohort%NOTFOUND;
v_count := v_count + 1;
v_total_gpa := v_total_gpa + v_rec.gpa;
DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_rec.full_name || ' (' || v_rec.student_id || ') | ' || v_rec.email || ' | GPA ' || v_rec.gpa);
END LOOP;
CLOSE c_cohort;
IF v_count > 0 THEN
v_avg_gpa := v_total_gpa / v_count;
ELSE
v_avg_gpa := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
DBMS_OUTPUT.PUT_LINE('Average GPA: ' || ROUND(v_avg_gpa, 2));
END;
/

-- ===========================================
-- TASK: Cursor Attributes (%ISOPEN, %ROWCOUNT)
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
-- %ROWCOUNT after the loop is only 5 because the loop stopped early once it reached the top 5 earners, it does not count the entire table.
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_emp IS
SELECT first_name, last_name, salary
FROM employees
ORDER BY salary DESC;
v_rec c_emp%ROWTYPE;
v_isopen_before VARCHAR2(5);
v_isopen_after VARCHAR2(5);
BEGIN
IF c_emp%ISOPEN THEN
v_isopen_before := 'TRUE';
ELSE
v_isopen_before := 'FALSE';
END IF;
DBMS_OUTPUT.PUT_LINE('Cursor state before open: ' || v_isopen_before);
OPEN c_emp;
IF c_emp%ISOPEN THEN
v_isopen_after := 'TRUE';
ELSE
v_isopen_after := 'FALSE';
END IF;
DBMS_OUTPUT.PUT_LINE('Cursor state after open: ' || v_isopen_after);
LOOP
FETCH c_emp INTO v_rec;
EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;
DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_rec.first_name || ' ' || v_rec.last_name || ' - RWF ' || v_rec.salary);
END LOOP;
DBMS_OUTPUT.PUT_LINE('Final %ROWCOUNT: ' || c_emp%ROWCOUNT);
CLOSE c_emp;
IF c_emp%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('Cursor state after close: TRUE');
ELSE
DBMS_OUTPUT.PUT_LINE('Cursor state after close: FALSE');
END IF;
END;
/

-- ===========================================
-- TASK: Parameterized Cursor FOR Loop
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_roster (p_course_id NUMBER) IS
SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
WHERE e.course_id = p_course_id
ORDER BY e.score DESC NULLS LAST;
v_course_name courses.course_name%TYPE;
v_count NUMBER;
v_graded NUMBER;
v_total_score NUMBER;
v_avg_score NUMBER;
BEGIN
FOR i IN 101..110 LOOP
IF i = 101 OR i = 103 OR i = 110 THEN
SELECT course_name INTO v_course_name FROM courses WHERE course_id = i;
DBMS_OUTPUT.PUT_LINE('--- ' || v_course_name || ' ---');
v_count := 0;
v_graded := 0;
v_total_score := 0;
FOR rec IN c_roster(i) LOOP
v_count := v_count + 1;
IF rec.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_total_score := v_total_score + rec.score;
DBMS_OUTPUT.PUT_LINE(rec.full_name || ' | Score: ' || rec.score || ' | Grade: ' || rec.grade);
ELSE
DBMS_OUTPUT.PUT_LINE(rec.full_name || ' | Score: Not graded | Grade: ' || NVL(rec.grade, 'N/A'));
END IF;
END LOOP;
IF v_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No students enrolled');
ELSE
IF v_graded > 0 THEN
v_avg_score := v_total_score / v_graded;
ELSE
v_avg_score := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
DBMS_OUTPUT.PUT_LINE('Average graded score: ' || ROUND(v_avg_score, 1));
END IF;
DBMS_OUTPUT.PUT_LINE('');
END IF;
END LOOP;
END;
/

-- ===========================================
-- TASK: Nested Cursors with Parameters
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_dept IS
SELECT department_name
FROM departments
ORDER BY department_name;
CURSOR c_high_earners (p_department VARCHAR2, p_min_salary NUMBER) IS
SELECT first_name || ' ' || last_name AS full_name, salary
FROM employees
WHERE department = p_department
AND salary > p_min_salary
ORDER BY salary DESC;
v_dept_name departments.department_name%TYPE;
v_avg_salary NUMBER;
v_dept_has_staff BOOLEAN;
v_total_listed NUMBER := 0;
BEGIN
FOR dept_rec IN c_dept LOOP
v_dept_name := dept_rec.department_name;
DBMS_OUTPUT.PUT_LINE('--- Department: ' || v_dept_name || ' ---');
BEGIN
SELECT AVG(salary) INTO v_avg_salary
FROM employees
WHERE department = v_dept_name;
IF v_avg_salary IS NULL THEN
v_dept_has_staff := FALSE;
ELSE
v_dept_has_staff := TRUE;
END IF;
EXCEPTION
WHEN NO_DATA_FOUND THEN
v_dept_has_staff := FALSE;
v_avg_salary := NULL;
END;
IF NOT v_dept_has_staff THEN
DBMS_OUTPUT.PUT_LINE('No staff in this department');
ELSE
FOR emp_rec IN c_high_earners(v_dept_name, v_avg_salary) LOOP
v_total_listed := v_total_listed + 1;
DBMS_OUTPUT.PUT_LINE(emp_rec.full_name || ' | Salary: ' || emp_rec.salary || ' | Above avg by: ' || ROUND(emp_rec.salary - v_avg_salary, 2));
END LOOP;
END IF;
DBMS_OUTPUT.PUT_LINE('');
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_listed);
END;
/


-- ===========================================
-- TASK: SYS_REFCURSOR with Multiple Reports
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
v_cursor SYS_REFCURSOR;
v_report VARCHAR2(20) := 'HONOURS';
v_student_id students.student_id%TYPE;
v_full_name VARCHAR2(100);
v_gpa students.gpa%TYPE;
v_enroll_date students.enrollment_date%TYPE;
BEGIN
IF v_report = 'HONOURS' THEN
OPEN v_cursor FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
ELSIF v_report = 'PROBATION' THEN
OPEN v_cursor FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE gpa < 3.0
ORDER BY gpa ASC;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN v_cursor FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE enrollment_date >= DATE '2024-09-01'
ORDER BY enrollment_date DESC;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
END IF;
IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
LOOP
FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
EXIT WHEN v_cursor%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
CLOSE v_cursor;
END IF;
END;
/

-- ===========================================
-- TASK: FOR UPDATE and WHERE CURRENT OF
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
-- FOR UPDATE locks the selected rows so no other user can change them while we are looping, and the locks are released when the transaction ends (COMMIT or ROLLBACK).
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_curved IS
SELECT student_id, score, grade
FROM enrollments
WHERE course_id = 101
AND score IS NOT NULL
AND score < 80
FOR UPDATE OF score, grade;
v_new_score NUMBER;
v_new_grade VARCHAR2(5);
v_curved_count NUMBER := 0;
BEGIN
FOR rec IN c_curved LOOP
v_new_score := rec.score + 3;
IF v_new_score > 100 THEN
v_new_score := 100;
END IF;
IF v_new_score >= 90 THEN
v_new_grade := 'A';
ELSIF v_new_score >= 80 THEN
v_new_grade := 'B';
ELSIF v_new_score >= 70 THEN
v_new_grade := 'C';
ELSIF v_new_score >= 60 THEN
v_new_grade := 'D';
ELSE
v_new_grade := 'F';
END IF;
UPDATE enrollments
SET score = v_new_score,
grade = v_new_grade
WHERE CURRENT OF c_curved;
v_curved_count := v_curved_count + 1;
DBMS_OUTPUT.PUT_LINE('Student ' || rec.student_id || ': ' || rec.score || ' (' || rec.grade || ') -> ' || v_new_score || ' (' || v_new_grade || ')');
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);
ROLLBACK;
END;
/

-- ===========================================
-- TASK: Computer Science Course Performance Report
-- Student1: Cyomoro Ruzigana Kenny | ID: 29323
-- Student2: Ishimwe Melissa | ID: 28478
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor, max_students
FROM courses
WHERE department = 'Computer Science'
ORDER BY course_code;
CURSOR c_enrollments (p_course_id NUMBER) IS
SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
WHERE e.course_id = p_course_id;
v_course_id courses.course_id%TYPE;
v_course_code courses.course_code%TYPE;
v_course_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER;
v_graded NUMBER;
v_min_score NUMBER;
v_max_score NUMBER;
v_total_score NUMBER;
v_avg_score NUMBER;
v_label VARCHAR2(20);
v_below_avg_names VARCHAR2(4000);
v_below_avg_count NUMBER;
v_total_below_avg NUMBER := 0;
v_courses_processed NUMBER := 0;
v_highest_avg NUMBER := 0;
v_highest_avg_course VARCHAR2(100);
v_is_open BOOLEAN := FALSE;
BEGIN
OPEN c_courses;
LOOP
FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor, v_max_students;
EXIT WHEN c_courses%NOTFOUND;
v_enrolled := 0;
v_graded := 0;
v_min_score := 999;
v_max_score := 0;
v_total_score := 0;
v_below_avg_names := '';
v_below_avg_count := 0;
FOR rec IN c_enrollments(v_course_id) LOOP
v_enrolled := v_enrolled + 1;
IF rec.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_total_score := v_total_score + rec.score;
IF rec.score < v_min_score THEN v_min_score := rec.score; END IF;
IF rec.score > v_max_score THEN v_max_score := rec.score; END IF;
END IF;
END LOOP;
IF v_graded > 0 THEN
v_avg_score := v_total_score / v_graded;
FOR rec2 IN c_enrollments(v_course_id) LOOP
IF rec2.score IS NOT NULL AND rec2.score < v_avg_score THEN
v_below_avg_names := v_below_avg_names || rec2.full_name || ', ';
v_below_avg_count := v_below_avg_count + 1;
END IF;
END LOOP;
ELSE
v_avg_score := 0;
v_min_score := 0;
v_max_score := 0;
END IF;
CASE
WHEN v_graded = 0 THEN v_label := 'No results yet';
WHEN v_avg_score >= 85 THEN v_label := 'Strong';
WHEN v_avg_score >= 75 THEN v_label := 'Satisfactory';
ELSE v_label := 'Needs Attention';
END CASE;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code || ' - ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || '/' || v_max_students);
DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
IF v_graded > 0 THEN
DBMS_OUTPUT.PUT_LINE('Min: ' || v_min_score || ' | Max: ' || v_max_score || ' | Avg: ' || ROUND(v_avg_score, 2));
END IF;
DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
IF v_below_avg_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Below avg: ' || SUBSTR(v_below_avg_names, 1, LENGTH(v_below_avg_names) - 2));
END IF;
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
v_courses_processed := v_courses_processed + 1;
v_total_below_avg := v_total_below_avg + v_below_avg_count;
IF v_graded > 0 AND v_avg_score > v_highest_avg THEN
v_highest_avg := v_avg_score;
v_highest_avg_course := v_course_code || ' - ' || v_course_name;
END IF;
END LOOP;
CLOSE c_courses;
DBMS_OUTPUT.PUT_LINE('Summary:');
DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_highest_avg_course || ' (' || ROUND(v_highest_avg, 2) || ')');
DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below_avg);
END;
/