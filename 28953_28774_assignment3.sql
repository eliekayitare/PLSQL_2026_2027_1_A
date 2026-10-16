-- INSY 8311 - Assignment 3: Cursors and Advanced Data Processing
-- COLUMN NAMES (verified against user_tab_columns):
--   STUDENTS    (student_id, first_name, last_name, email, gpa, enrollment_date)
--   COURSES     (course_id, course_code, course_name, credits, department, instructor, max_students)
--   ENROLLMENTS (enrollment_id, student_id, course_id, score, grade, status)
--   EMPLOYEES   (employee_id, first_name, last_name, salary, department  <- text, matches departments.department_name)
--   DEPARTMENTS (department_id, department_name)
-- Run in SQL Developer with "Run Script" (F5). Run each block separately for screenshots.
-- ##########################################################################
SET SERVEROUTPUT ON

-- ===========================================
-- TASK A1: SQL - Students with average score >= 85, ranked
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
-- Only graded enrollments are counted (WHERE score IS NOT NULL).
-- HAVING filters the groups after aggregation; RANK() is computed on the unrounded average.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(*)                           AS graded_courses,
       ROUND(AVG(e.score), 1)             AS avg_score,
       MAX(e.score)                       AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY avg_rank;

-- ===========================================
-- TASK A2: Numeric FOR loop + SELECT INTO + CASE + IF counters
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
-- README note: this runs 2 queries per course (30 total) because each iteration does its own SELECT INTO.
-- A single explicit cursor (or cursor FOR loop) over one JOIN/GROUP BY query would do it in one pass.
DECLARE
  v_code     courses.course_code%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_rate     NUMBER;          
  v_label    VARCHAR2(20);
  v_low      NUMBER := 0;
  v_mod      NUMBER := 0;
  v_high     NUMBER := 0;
BEGIN
  FOR i IN 101..115 LOOP
    SELECT course_code, credits, max_students
    INTO   v_code, v_credits, v_max
    FROM   courses WHERE course_id = i;

SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = i;
 v_rate := v_enrolled / v_max * 100;
 v_label := CASE
 WHEN v_rate < 20 THEN 'Low Demand'
 WHEN v_rate < 50 THEN 'Moderate Demand'
 ELSE 'High Demand'
END;

 IF v_label = 'Low Demand' THEN
 v_low := v_low + 1;
 ELSIF v_label = 'Moderate Demand' THEN
 v_mod := v_mod + 1;
 ELSE
 v_high := v_high + 1;
 END IF;

 DBMS_OUTPUT.PUT_LINE(v_code || ' | Credits: ' || v_credits || ' | Enrolled: ' || v_enrolled
                         || ' | Fill rate: ' || ROUND(v_rate, 1) || '% | ' || v_label);
END LOOP;

DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low);
DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_mod);
DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high);
END;
/

-- ===========================================
-- TASK B1: SQL%FOUND and SQL%ROWCOUNT
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
BEGIN

UPDATE enrollments
SET    status = 'Completed'
WHERE  score IS NOT NULL
AND    course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');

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
-- TASK B2 (Run 1): SQL%NOTFOUND - student 1050, course 999
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
-- SQL%ISOPEN is always FALSE because Oracle opens an implicit cursor, executes the statement
-- and closes it automatically before control returns to us, so it is never open for our code to see.
DECLARE
v_student_id enrollments.student_id%TYPE := 1050;
v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
DELETE FROM enrollments
WHERE  student_id = v_student_id AND course_id = v_course_id;

IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;
 
ROLLBACK;
END;
/

-- ===========================================
-- TASK B2 (Run 2): SQL%NOTFOUND - student 1050, course 105
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE
v_student_id enrollments.student_id%TYPE := 1050;
v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
DELETE FROM enrollments
WHERE  student_id = v_student_id AND course_id = v_course_id;

IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed');
END IF;
  
ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE
CURSOR c_cohort IS
SELECT student_id,
 first_name || ' ' || last_name AS full_name,
 email,
 gpa
FROM   students
WHERE  enrollment_date = DATE '2024-09-01'
ORDER  BY gpa DESC;
r_stu     c_cohort%ROWTYPE;   -- record shaped exactly like the cursor's row
v_count   NUMBER := 0;
v_sum_gpa NUMBER := 0;
BEGIN
OPEN c_cohort;
LOOP
 FETCH c_cohort INTO r_stu;
 EXIT WHEN c_cohort%NOTFOUND;
 v_count   := v_count + 1;
 v_sum_gpa := v_sum_gpa + r_stu.gpa;   -- running total instead of AVG()

DBMS_OUTPUT.PUT_LINE(v_count || '. ' || r_stu.full_name || ' (' || r_stu.student_id || ') | '
|| r_stu.email || ' | GPA ' || TO_CHAR(r_stu.gpa, 'FM0.0'));
END LOOP;
CLOSE c_cohort;
DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
IF v_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || ROUND(v_sum_gpa / v_count, 2));
END IF;

EXCEPTION
WHEN OTHERS THEN
IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF;   -- never leave a cursor open on error
DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/

-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN, %ROWCOUNT)
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
-- %ROWCOUNT after the loop is 5, not 40, because it counts rows FETCHED SO FAR,
-- and we stopped fetching after the 5th row. It is not the size of the table.
DECLARE
CURSOR c_emp IS
SELECT employee_id, first_name || ' ' || last_name AS full_name, salary
FROM   employees
ORDER  BY salary DESC;
  r_emp c_emp%ROWTYPE;
BEGIN
DBMS_OUTPUT.PUT_LINE('State before OPEN: ' || CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
OPEN c_emp;
DBMS_OUTPUT.PUT_LINE('State after OPEN: ' || CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);

LOOP
FETCH c_emp INTO r_emp;
EXIT WHEN c_emp%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || r_emp.full_name || ' - ' || r_emp.salary);
EXIT WHEN c_emp%ROWCOUNT >= 5;   -- stop after top 5 using %ROWCOUNT, no extra counter
END LOOP;

DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
CLOSE c_emp;
DBMS_OUTPUT.PUT_LINE('State after CLOSE: ' || CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
EXCEPTION
WHEN OTHERS THEN
IF c_emp%ISOPEN THEN CLOSE c_emp; END IF;
DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;

-- ===========================================
-- TASK D1: Parameterised cursor + cursor FOR loop (Course Roster)
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE
v_ids   SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST(101, 103, 110);
CURSOR c_roster (p_course_id enrollments.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
WHERE  e.course_id = p_course_id
ORDER  BY e.score DESC NULLS LAST;      -- highest first, ungraded last
v_cname  courses.course_name%TYPE;
v_total  NUMBER;
v_graded NUMBER;
v_sum    NUMBER;
BEGIN
FOR i IN 1 .. v_ids.COUNT LOOP
SELECT course_name INTO v_cname FROM courses WHERE course_id = v_ids(i);
DBMS_OUTPUT.PUT_LINE('=== ' || v_cname || ' (course ' || v_ids(i) || ') ===');
v_total := 0; v_graded := 0; v_sum := 0;

FOR r IN c_roster(v_ids(i)) LOOP
v_total := v_total + 1;
IF r.score IS NULL THEN
DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | Not graded');
ELSE
v_graded := v_graded + 1;
v_sum    := v_sum + r.score;
DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | ' || r.score || ' | ' || NVL(r.grade, '-'));
END IF;
END LOOP;

IF v_total = 0 THEN
DBMS_OUTPUT.PUT_LINE('  No students enrolled');
ELSE
DBMS_OUTPUT.PUT_LINE('  Students: ' || v_total || ' | Graded: ' || v_graded || ' | Average: '
|| CASE WHEN v_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_sum / v_graded, 1)) END);
END IF;
END LOOP;
END;
/

-- ===========================================
-- TASK D2: Staff above department average (nested cursors, 2 parameters)
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE
CURSOR c_dept IS SELECT department_id, department_name FROM departments ORDER BY department_name;
CURSOR c_above (p_department employees.department%TYPE, p_min_salary employees.salary%TYPE) IS
SELECT first_name || ' ' || last_name AS full_name, salary
FROM   employees
WHERE  department = p_department AND salary > p_min_salary
ORDER  BY salary DESC;
v_staff NUMBER;
v_avg   NUMBER;
v_listed NUMBER;
v_grand  NUMBER := 0;
BEGIN
FOR d IN c_dept LOOP
DBMS_OUTPUT.PUT_LINE('--- ' || d.department_name || ' ---');
SELECT COUNT(*), AVG(salary) INTO v_staff, v_avg
FROM   employees WHERE department = d.department_name;

IF v_staff = 0 THEN
DBMS_OUTPUT.PUT_LINE('  No staff in this department');
ELSE
DBMS_OUTPUT.PUT_LINE('  Average salary: ' || ROUND(v_avg, 2));
v_listed := 0;
FOR e IN c_above(d.department_name, v_avg) LOOP
v_listed := v_listed + 1;
v_grand  := v_grand + 1;
DBMS_OUTPUT.PUT_LINE('  ' || e.full_name || ' | ' || e.salary || ' | +' || ROUND(e.salary - v_avg, 2) || ' above average');
END LOOP;
IF v_listed = 0 THEN
DBMS_OUTPUT.PUT_LINE('  No employees above average');
END IF;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_grand);
END;
/

-- ===========================================
-- TASK E1: Cursor variable (SYS_REFCURSOR) - change v_report for each of 4 runs:
--          'HONOURS', 'PROBATION', 'NEW_INTAKE', 'SOMETHING_ELSE'
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE
v_report VARCHAR2(20) := 'HONOURS';     
rc       SYS_REFCURSOR;
v_id     students.student_id%TYPE;
v_name   VARCHAR2(100);
v_gpa    students.gpa%TYPE;
v_date   students.enrollment_date%TYPE;
BEGIN
  
IF v_report = 'HONOURS' THEN
OPEN rc FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
ELSIF v_report = 'PROBATION' THEN
OPEN rc FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN rc FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
RETURN;                       
END IF;

DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
LOOP
FETCH rc INTO v_id, v_name, v_gpa, v_date;
EXIT WHEN rc%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || v_name || ' | GPA ' || v_gpa || ' | ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('Rows: ' || rc%ROWCOUNT);
CLOSE rc;
EXCEPTION
WHEN OTHERS THEN
IF rc%ISOPEN THEN CLOSE rc; END IF;
DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/

-- ===========================================
-- TASK F1: FOR UPDATE OF + WHERE CURRENT OF (curve for course 101)
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
-- FOR UPDATE locks the selected rows so no other session can change them between our SELECT and UPDATE
-- (prevents lost updates). Locks are released on COMMIT or ROLLBACK (here: our ROLLBACK).
-- COMMIT would have made the curve permanent.
DECLARE
CURSOR c_curve IS
SELECT student_id, score, grade
FROM   enrollments
WHERE  course_id = 101 AND score IS NOT NULL AND score < 80
FOR UPDATE OF score, grade;
v_new_score enrollments.score%TYPE;
v_new_grade enrollments.grade%TYPE;
v_count     NUMBER := 0;
BEGIN
FOR r IN c_curve LOOP
v_new_score := LEAST(r.score + 3, 100);          -- +3 points, capped at 100
v_new_grade := CASE
WHEN v_new_score >= 90 THEN 'A'
WHEN v_new_score >= 80 THEN 'B'
WHEN v_new_score >= 70 THEN 'C'
WHEN v_new_score >= 60 THEN 'D'
ELSE 'F'
END;

UPDATE enrollments
SET    score = v_new_score, grade = v_new_grade
WHERE  CURRENT OF c_curve;
v_count := v_count + 1;
DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || r.score || ' (' || r.grade || ') -> '
|| v_new_score || ' (' || v_new_grade || ')');
END LOOP;
DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
ROLLBACK;                                          -- releases locks and restores lab data
DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student 1: KEZA NTIRIVAMUNDA Belyse | ID: 28953
-- Student 2: MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
DECLARE

CURSOR c_course IS
SELECT course_id, course_code, course_name, instructor, max_students
FROM   courses
WHERE  department = 'Computer Science'
ORDER  BY course_code;
r_course c_course%ROWTYPE;

CURSOR c_enr (p_course_id enrollments.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
WHERE  e.course_id = p_course_id;

v_enrolled NUMBER; v_graded NUMBER; v_sum NUMBER;
v_min NUMBER; v_max NUMBER; v_avg NUMBER;
v_label VARCHAR2(20);
v_below NUMBER;                   
v_total_below NUMBER := 0;
v_courses NUMBER := 0;
v_best_avg NUMBER := -1;
v_best_course courses.course_code%TYPE;
BEGIN
OPEN c_course;
LOOP
FETCH c_course INTO r_course;
EXIT WHEN c_course%NOTFOUND;
v_courses := v_courses + 1;
v_enrolled := 0; v_graded := 0; v_sum := 0; v_min := NULL; v_max := NULL; v_below := 0;

FOR r IN c_enr(r_course.course_id) LOOP
v_enrolled := v_enrolled + 1;
IF r.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum := v_sum + r.score;
IF v_min IS NULL OR r.score < v_min THEN v_min := r.score; END IF;
IF v_max IS NULL OR r.score > v_max THEN v_max := r.score; END IF;
END IF;
END LOOP;

IF v_graded > 0 THEN v_avg := v_sum / v_graded; ELSE v_avg := NULL; END IF;

v_label := CASE
WHEN v_graded = 0 THEN 'No results yet'
WHEN v_avg >= 85 THEN 'Strong'
WHEN v_avg >= 75 THEN 'Satisfactory'
ELSE 'Needs Attention'
END;

DBMS_OUTPUT.PUT_LINE('------------------------------------------');
DBMS_OUTPUT.PUT_LINE(r_course.course_code || ' - ' || r_course.course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || r_course.instructor);
DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || r_course.max_students);
DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
IF v_graded > 0 THEN
DBMS_OUTPUT.PUT_LINE('Min: ' || v_min || ' | Max: ' || v_max || ' | Avg: ' || ROUND(v_avg, 2));
END IF;
DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);

IF v_graded > 0 THEN
DBMS_OUTPUT.PUT_LINE('Below average:');
FOR r IN c_enr(r_course.course_id) LOOP
IF r.score IS NOT NULL AND r.score < v_avg THEN
v_below := v_below + 1;
DBMS_OUTPUT.PUT_LINE('   ' || r.full_name || ' (' || r.score || ')');
END IF;
END LOOP;
IF v_below = 0 THEN DBMS_OUTPUT.PUT_LINE('   (none)'); END IF;
v_total_below := v_total_below + v_below;

IF v_avg > v_best_avg THEN        
v_best_avg := v_avg;
v_best_course := r_course.course_code;
END IF;
END IF;
END LOOP;
CLOSE c_course;

DBMS_OUTPUT.PUT_LINE('==========================================');
DBMS_OUTPUT.PUT_LINE('SUMMARY');
DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses);
IF v_best_course IS NOT NULL THEN
DBMS_OUTPUT.PUT_LINE('Highest average: ' || v_best_course || ' (' || ROUND(v_best_avg, 2) || ')');
END IF;
DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
EXCEPTION
WHEN OTHERS THEN
IF c_course%ISOPEN THEN CLOSE c_course; END IF;
DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
