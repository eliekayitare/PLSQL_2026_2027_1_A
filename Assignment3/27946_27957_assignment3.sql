-- ============================================================
-- Database Development with PL/SQL - Assignment 3
-- Cursors and Advanced Data Processing (Group Assignment)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- Schema: lecturer user
-- ============================================================

SET SERVEROUTPUT ON
SET VERIFY OFF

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

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- The cursor returns the students of the 2024-09-01 cohort, best GPA first
-- (student_id breaks ties so the order is always the same).
-- r_student is declared as c_cohort%ROWTYPE, so it has exactly the cursor's columns.
-- OPEN runs the query, FETCH takes one row per turn, EXIT WHEN %NOTFOUND stops
-- after the last row, and CLOSE frees the cursor.
-- The average GPA is built inside the loop (a running total divided by the count),
-- not with AVG. If an error happens, the EXCEPTION section closes the cursor.
DECLARE
CURSOR c_cohort IS
SELECT student_id,
first_name || ' ' || last_name AS full_name, email, gpa
FROM students
WHERE enrollment_date = DATE '2024-09-01'
ORDER BY gpa DESC, student_id;

r_student c_cohort%ROWTYPE;
v_count NUMBER := 0;
v_total_gpa NUMBER := 0;
BEGIN
OPEN c_cohort;
LOOP
FETCH c_cohort INTO r_student;
EXIT WHEN c_cohort%NOTFOUND;

v_count     := v_count + 1;
v_total_gpa := v_total_gpa + r_student.gpa;

DBMS_OUTPUT.PUT_LINE(v_count || '. ' || r_student.full_name || ' (' || r_student.student_id || ') | ' || r_student.email || ' | GPA ' || TO_CHAR(r_student.gpa, 'FM0.0'));
END LOOP;
CLOSE c_cohort;

DBMS_OUTPUT.PUT_LINE('-----------------------------------');
DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
IF v_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || TO_CHAR(ROUND(v_total_gpa / v_count, 2), 'FM0.00'));
END IF;
EXCEPTION
WHEN OTHERS THEN
IF c_cohort%ISOPEN THEN
CLOSE c_cohort;
END IF;
RAISE;
END;
/


-- ===========================================
-- TASK C2: Explicit Cursor Attributes (%ISOPEN and %ROWCOUNT)
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- The cursor lists all employees, highest salary first.
-- %ISOPEN is checked three times: before OPEN (closed), after OPEN (open)
-- and after CLOSE (closed again).
-- %ROWCOUNT is the number of rows fetched so far, so it numbers each line
-- and also stops the loop once 5 rows have been fetched. No extra counter is used.
-- Why %ROWCOUNT is 5 after the loop and not 40: %ROWCOUNT counts the rows we have
-- FETCHED so far, not the rows the query could return. We stopped after 5 fetches,
-- so the other 35 employees were never fetched.
-- %ROWCOUNT is printed before CLOSE, because reading it after CLOSE raises INVALID_CURSOR.
DECLARE
CURSOR c_top IS
SELECT first_name || ' ' || last_name AS full_name,
salary
FROM employees
ORDER BY salary DESC;

r_emp c_top%ROWTYPE;
BEGIN
DBMS_OUTPUT.PUT_LINE('Before OPEN: cursor is ' || CASE WHEN c_top%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);

OPEN c_top;
DBMS_OUTPUT.PUT_LINE('After OPEN: cursor is '  || CASE WHEN c_top%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);

LOOP
FETCH c_top INTO r_emp;
EXIT WHEN c_top%NOTFOUND;

DBMS_OUTPUT.PUT_LINE(c_top%ROWCOUNT || '. ' || r_emp.full_name ||
' - RWF ' || TO_CHAR(r_emp.salary, 'FM999,999'));

EXIT WHEN c_top%ROWCOUNT = 5;
END LOOP;

DBMS_OUTPUT.PUT_LINE('Rows fetched (%ROWCOUNT): ' || c_top%ROWCOUNT);

CLOSE c_top;
DBMS_OUTPUT.PUT_LINE('After CLOSE: cursor is ' || CASE WHEN c_top%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
EXCEPTION
WHEN OTHERS THEN
IF c_top%ISOPEN THEN
CLOSE c_top;
END IF;
RAISE;
END;
/



-- ===========================================
-- TASK D1: Cursor FOR Loop with a Parameter - Course Roster
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- c_roster takes one parameter, p_course_id, and returns that course's students.
-- ORDER BY score DESC NULLS LAST puts the best scores first and ungraded students last
-- (in Oracle, NULLs would come FIRST in a DESC sort without NULLS LAST).
-- A small VARRAY holds the three course IDs, and the outer FOR loop goes through them.
-- The cursor FOR loop opens, fetches and closes c_roster by itself for each course.
-- Counters are reset for every course, and the average uses only graded scores.
DECLARE
TYPE t_course_ids IS VARRAY(3) OF courses.course_id%TYPE;
v_courses t_course_ids := t_course_ids(101, 103, 110);

CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name,
e.score,
e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
WHERE e.course_id = p_course_id
ORDER BY e.score DESC NULLS LAST;

v_course_name courses.course_name%TYPE;
v_count       NUMBER;
v_graded      NUMBER;
v_sum         NUMBER;
BEGIN
FOR i IN 1 .. v_courses.COUNT LOOP
SELECT course_name
INTO v_course_name
FROM courses
WHERE course_id = v_courses(i);

DBMS_OUTPUT.PUT_LINE('===== ' || v_course_name || ' (' || v_courses(i) || ') =====');

v_count  := 0;
v_graded := 0;
v_sum    := 0;

FOR r IN c_roster(v_courses(i)) LOOP
v_count := v_count + 1;

IF r.score IS NULL THEN
DBMS_OUTPUT.PUT_LINE(v_count || '. ' || r.full_name || ' | Not graded');
ELSE
v_graded := v_graded + 1;
v_sum    := v_sum + r.score;
DBMS_OUTPUT.PUT_LINE(v_count || '. ' || r.full_name || ' | ' || r.score || ' (' || r.grade || ')');
END IF;
END LOOP;

IF v_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No students enrolled');
ELSE
DBMS_OUTPUT.PUT_LINE('Students: ' || v_count || ' | Graded: ' || v_graded);
IF v_graded > 0 THEN
DBMS_OUTPUT.PUT_LINE('Average of graded scores: ' || ROUND(v_sum / v_graded, 2));
ELSE
DBMS_OUTPUT.PUT_LINE('Average of graded scores: no graded scores yet');
END IF;
END IF;
DBMS_OUTPUT.PUT_LINE(' ');
END LOOP;
END;
/


-- ===========================================
-- TASK D2: Two-Parameter Cursor - Staff Above Their Department Average
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- The outer cursor FOR loop goes through every department.
-- For each one, a single-row SELECT INTO gets the number of staff and the average salary.
-- The inner cursor takes two parameters: the department and a minimum salary.
-- We pass the department's average as p_min_salary, so it only returns the people
-- earning MORE than their own department's average.
-- A department with no staff (English) skips the inner cursor and prints a message.
DECLARE
CURSOR c_depts IS
SELECT department_name
FROM departments
ORDER BY department_id;

CURSOR c_staff (p_department employees.department%TYPE,
p_min_salary NUMBER) IS
SELECT first_name || ' ' || last_name AS full_name, salary
 FROM employees
WHERE department = p_department
AND salary > p_min_salary
ORDER BY salary DESC;

v_staff_count NUMBER;
v_avg_salary  NUMBER;
v_total       NUMBER := 0;
BEGIN
FOR d IN c_depts LOOP
DBMS_OUTPUT.PUT_LINE('===== ' || d.department_name || ' =====');

SELECT COUNT(*), AVG(salary)
INTO v_staff_count, v_avg_salary
FROM employees
WHERE department = d.department_name;

IF v_staff_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No staff in this department');
ELSE
DBMS_OUTPUT.PUT_LINE('Average salary: RWF ' || TO_CHAR(v_avg_salary, 'FM999,990.00'));

FOR s IN c_staff(d.department_name, v_avg_salary) LOOP
v_total := v_total + 1;
DBMS_OUTPUT.PUT_LINE('  ' || RPAD(s.full_name, 20) || ' RWF ' ||
                             LPAD(TO_CHAR(s.salary, 'FM999,999'), 7) ||
                             ' | +' || TO_CHAR(s.salary - v_avg_salary, 'FM999,990.00') || ' above average');
END LOOP;
END IF;
DBMS_OUTPUT.PUT_LINE(' ');
END LOOP;

DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/

-- ===========================================
-- TASK E1: Cursor Variable (SYS_REFCURSOR) - One Cursor, Three Reports
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- c_report is a cursor VARIABLE: its query is not fixed when it is declared.
-- The IF/ELSIF opens it FOR a different query depending on v_report.
-- All three queries return the same four columns, so one common loop can
-- fetch and print any of them.
-- For an unknown report type we print a message and never open the cursor.
-- %ROWCOUNT gives the number of rows fetched, then the cursor is closed.
-- Run this block four times, typing HONOURS, PROBATION, NEW_INTAKE and any
-- other word (for example TEST) when SQL Developer asks for report_type.
DECLARE
c_report   SYS_REFCURSOR;
v_report   VARCHAR2(20) := UPPER(TRIM('&report_type'));
v_id       students.student_id%TYPE;
v_name     VARCHAR2(101);
v_gpa      students.gpa%TYPE;
v_date     students.enrollment_date%TYPE;
v_opened   BOOLEAN := TRUE;
BEGIN
DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

IF v_report = 'HONOURS' THEN
OPEN c_report FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC, student_id;
ELSIF v_report = 'PROBATION' THEN
OPEN c_report FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE gpa < 3.0
ORDER BY gpa ASC, student_id;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN c_report FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE enrollment_date >= DATE '2024-09-01'
ORDER BY enrollment_date DESC, student_id;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
v_opened := FALSE;
END IF;

IF v_opened THEN
LOOP
FETCH c_report INTO v_id, v_name, v_gpa, v_date;
EXIT WHEN c_report%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || RPAD(v_name, 18) || ' | GPA ' ||
                          TO_CHAR(v_gpa, 'FM0.0') || ' | ' || TO_CHAR(v_date, 'DD-MON-YYYY'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('Rows: ' || c_report%ROWCOUNT);
CLOSE c_report;
END IF;
EXCEPTION
WHEN OTHERS THEN
IF c_report%ISOPEN THEN
CLOSE c_report;
END IF;
RAISE;
END;
/





-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF - Score Curve for Course 101
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- The cursor selects the graded enrollments of course 101 with a score below 80.
-- FOR UPDATE OF score, grade LOCKS those rows as soon as the cursor opens,
-- so nobody else can change them while we are curving them. It protects against
-- "lost updates", where another session changes the same row at the same time
-- and one of the two changes is silently overwritten.
-- The locks are released when the transaction ends, with COMMIT or ROLLBACK.
-- WHERE CURRENT OF c_curve updates exactly the row the cursor is on, with no need
-- to repeat the WHERE condition.
-- New score = score + 3, but never above 100 (LEAST). The grade is recalculated
-- from the new score with the scale from Assignment 2.
-- ROLLBACK undoes the curve and releases the locks. COMMIT would have saved the new
-- scores and grades permanently and also released the locks.
DECLARE
CURSOR c_curve IS
SELECT student_id, score, grade
FROM enrollments
WHERE course_id = 101
AND score IS NOT NULL
AND score < 80
ORDER BY score
FOR UPDATE OF score, grade;

v_new_score enrollments.score%TYPE;
v_new_grade enrollments.grade%TYPE;
v_curved    NUMBER := 0;
BEGIN
FOR r IN c_curve LOOP
v_new_score := LEAST(r.score + 3, 100);

v_new_grade := CASE
WHEN v_new_score >= 90 THEN 'A'
WHEN v_new_score >= 80 THEN 'B'
WHEN v_new_score >= 70 THEN 'C'
WHEN v_new_score >= 60 THEN 'D'
ELSE 'F'
END;

UPDATE enrollments
SET score = v_new_score, grade = v_new_grade
WHERE CURRENT OF c_curve;

v_curved := v_curved + 1;
DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
                     TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
                     TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
END LOOP;

DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);

ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back');
EXCEPTION
WHEN OTHERS THEN
ROLLBACK;
RAISE;
END;
/


-- ===========================================
-- TASK G1: Combined Challenge - Computer Science Course Performance Report
-- Students: Cedrick Rukundo (27946) | Muhirwa Evase (27957)
-- ===========================================
-- Outer cursor (explicit, OPEN-FETCH-CLOSE): the Computer Science courses by course_code.
-- Inner cursor (with parameter p_course_id, used in cursor FOR loops): one course's enrollments.
-- For each course the inner cursor is used TWICE:
--   pass 1 counts students and graded scores and finds the min, max and total,
--   pass 2 lists the students below the average (we only know the average after pass 1).
-- A CASE gives the label. Everything is calculated inside the loops; no aggregate query.
-- At the end we print how many courses were processed, the best course and the
-- total number of below-average students. If an error happens, the outer cursor is closed.
DECLARE
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor, max_students
FROM courses
WHERE department = 'Computer Science'
ORDER BY course_code;

CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name,
e.score
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
WHERE e.course_id = p_course_id
ORDER BY s.student_id;

r_course      c_courses%ROWTYPE;
v_enrolled    NUMBER;
v_graded      NUMBER;
v_sum         NUMBER;
v_min         enrollments.score%TYPE;
v_max         enrollments.score%TYPE;
v_avg         NUMBER;
v_label       VARCHAR2(20);
v_below_names VARCHAR2(4000);
v_below_count NUMBER;

v_courses_done NUMBER := 0;
v_best_avg     NUMBER;
v_best_course  courses.course_name%TYPE;
v_total_below  NUMBER := 0;
BEGIN
OPEN c_courses;
LOOP
FETCH c_courses INTO r_course;
EXIT WHEN c_courses%NOTFOUND;

v_courses_done := v_courses_done + 1;
v_enrolled := 0;
v_graded   := 0;
v_sum      := 0;
v_min      := NULL;
v_max      := NULL;
v_avg      := NULL;

-- pass 1: counts, min, max and total of the graded scores
FOR e IN c_enrollments(r_course.course_id) LOOP
v_enrolled := v_enrolled + 1;
IF e.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum    := v_sum + e.score;
IF v_min IS NULL OR e.score < v_min THEN v_min := e.score; END IF;
IF v_max IS NULL OR e.score > v_max THEN v_max := e.score; END IF;
END IF;
END LOOP;

IF v_graded > 0 THEN
v_avg := v_sum / v_graded;
END IF;

v_label := CASE
WHEN v_graded = 0 THEN 'No results yet'
WHEN v_avg >= 85  THEN 'Strong'
WHEN v_avg >= 75  THEN 'Satisfactory'
ELSE 'Needs Attention'
END;

-- pass 2: the students below this course's average
v_below_names := NULL;
v_below_count := 0;
IF v_graded > 0 THEN
FOR e IN c_enrollments(r_course.course_id) LOOP
IF e.score IS NOT NULL AND e.score < v_avg THEN
v_below_count := v_below_count + 1;
v_below_names := v_below_names ||
CASE WHEN v_below_count > 1 THEN ', ' END || e.full_name;
END IF;
END LOOP;
END IF;
v_total_below := v_total_below + v_below_count;

-- keep track of the course with the highest average
IF v_avg IS NOT NULL AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
v_best_avg    := v_avg;
v_best_course := r_course.course_name;
END IF;

DBMS_OUTPUT.PUT_LINE('===== ' || r_course.course_code || ': ' || r_course.course_name || ' =====');
DBMS_OUTPUT.PUT_LINE('Instructor: ' || r_course.instructor);
DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || r_course.max_students ||
                         ' | Graded: ' || v_graded);
IF v_graded > 0 THEN
DBMS_OUTPUT.PUT_LINE('Min: ' || v_min || ' | Max: ' || v_max ||
                           ' | Average: ' || ROUND(v_avg, 2));
END IF;
DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);
DBMS_OUTPUT.PUT_LINE('Below average: ' || NVL(v_below_names, 'None'));
DBMS_OUTPUT.PUT_LINE(' ');
END LOOP;
CLOSE c_courses;

DBMS_OUTPUT.PUT_LINE('=============== SUMMARY ===============');
DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_done);
IF v_best_course IS NOT NULL THEN
DBMS_OUTPUT.PUT_LINE('Highest average: ' || v_best_course || ' (' || ROUND(v_best_avg, 2) || ')');
END IF;
DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
EXCEPTION
WHEN OTHERS THEN
IF c_courses%ISOPEN THEN
CLOSE c_courses;
END IF;
RAISE;
END;
/

