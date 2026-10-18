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