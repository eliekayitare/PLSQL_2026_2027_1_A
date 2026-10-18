-- INSY 8311 - Assignment 3: Cursors and Advanced Data Processing
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- Schema: XEPDB1, connected as LECTURER

SET SERVEROUTPUT ON;

------------------------------------------------------------
-- SECTION A - recap
------------------------------------------------------------

-- TASK A1: students averaging 85+, ranked
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- group by student, only keep graded enrollments (score not null),
-- HAVING cuts it down to avg >= 85, then RANK() orders them.
-- window function runs after the GROUP BY/HAVING so it only sees
-- the students that made the cut
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS avg_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY avg_rank;


-- TASK A2: course fill rate, no cursors allowed here
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- just loop course_id 101 to 115 and pull each course with SELECT INTO.
-- label comes from CASE, counts are tracked separately with IF like the
-- task wants (label = CASE, counting = IF)
DECLARE
  v_course_code    courses.course_code%TYPE;
  v_credits        courses.credits%TYPE;
  v_max_students   courses.max_students%TYPE;
  v_enrolled       NUMBER;
  v_fill_rate      NUMBER;
  v_label          VARCHAR2(20);
  v_low_count      NUMBER := 0;
  v_moderate_count NUMBER := 0;
  v_high_count     NUMBER := 0;
BEGIN
  FOR v_course_id IN 101..115 LOOP
    SELECT course_code, credits, max_students
    INTO v_course_code, v_credits, v_max_students
    FROM courses
    WHERE course_id = v_course_id;

    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = v_course_id;

    v_fill_rate := ROUND(v_enrolled / v_max_students * 100, 1);

    v_label := CASE
      WHEN v_fill_rate < 20 THEN 'Low Demand'
      WHEN v_fill_rate < 50 THEN 'Moderate Demand'
      ELSE 'High Demand'
    END;

    -- counting the labels with IF, as asked
    IF v_label = 'Low Demand' THEN
      v_low_count := v_low_count + 1;
    ELSIF v_label = 'Moderate Demand' THEN
      v_moderate_count := v_moderate_count + 1;
    ELSE
      v_high_count := v_high_count + 1;
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits || ' | Enrolled: '
      || v_enrolled || '/' || v_max_students || ' | Fill Rate: ' || v_fill_rate
      || '% | ' || v_label);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('---');
  DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
  DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/


------------------------------------------------------------
-- SECTION B - implicit cursors
------------------------------------------------------------

-- TASK B1: SQL%ROWCOUNT / SQL%FOUND
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- single UPDATE, course ids come from a subquery on COURSES.department
-- (not typed in by hand). check SQL%FOUND right after, then print
-- SQL%ROWCOUNT for the actual number changed
DECLARE
BEGIN
  UPDATE enrollments
  SET status = 'Completed'
  WHERE score IS NOT NULL
  AND course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');

  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- TASK B2 (run 1/2 - student 1050, course 999 - should NOT match anything)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- why SQL%ISOPEN is always FALSE here: Oracle opens + closes the implicit
-- SQL cursor for you around the DML statement itself, so by the time we
-- get to check it in our own code it's already closed again
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
  DELETE FROM enrollments
  WHERE student_id = v_student_id AND course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  ROLLBACK;
END;
/

-- TASK B2 (run 2/2 - student 1050, course 105 - this one exists)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
  DELETE FROM enrollments
  WHERE student_id = v_student_id AND course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  ROLLBACK;
END;
/


------------------------------------------------------------
-- SECTION C - explicit cursors + attributes
------------------------------------------------------------

-- TASK C1: OPEN/FETCH/CLOSE, 2024-09-01 cohort
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- record var is c_cohort%ROWTYPE so it matches the cursor's own select
-- list (student_id, full_name, email, gpa), not the raw students table.
-- total + average gpa are built up manually inside the loop, no AVG()
DECLARE
  CURSOR c_cohort IS
    SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
    FROM students
    WHERE enrollment_date = DATE '2024-09-01'
    ORDER BY gpa DESC;

  v_student c_cohort%ROWTYPE;
  v_count   NUMBER := 0;
  v_gpa_sum NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_student;
    EXIT WHEN c_cohort%NOTFOUND;

    v_count := v_count + 1;
    v_gpa_sum := v_gpa_sum + v_student.gpa;

    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name || ' (' || v_student.student_id
      || ') | ' || v_student.email || ' | GPA ' || v_student.gpa);
  END LOOP;
  CLOSE c_cohort;

  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average GPA: ' || ROUND(v_gpa_sum / v_count, 2));
  END IF;
END;
/


-- TASK C2: cursor attributes - top 5 earners
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- %ROWCOUNT does double duty here: numbers each printed line AND stops
-- the loop once it hits 5, no extra counter variable needed.
-- why %ROWCOUNT after the loop isn't "all the employees": we deliberately
-- stop fetching at 5, so it just reflects how many rows we actually pulled
-- before bailing out, not the table's full row count
DECLARE
  CURSOR c_salary IS
    SELECT first_name, last_name, salary FROM employees ORDER BY salary DESC;
  v_emp c_salary%ROWTYPE;
BEGIN
  IF c_salary%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('Cursor open: TRUE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cursor open: FALSE');
  END IF;

  OPEN c_salary;

  IF c_salary%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('Cursor open: TRUE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cursor open: FALSE');
  END IF;

  LOOP
    FETCH c_salary INTO v_emp;
    EXIT WHEN c_salary%NOTFOUND;

    DBMS_OUTPUT.PUT_LINE(c_salary%ROWCOUNT || '. ' || v_emp.first_name || ' ' || v_emp.last_name
      || ' - ' || v_emp.salary);

    EXIT WHEN c_salary%ROWCOUNT = 5;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final ROWCOUNT: ' || c_salary%ROWCOUNT);

  CLOSE c_salary;

  IF c_salary%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('Cursor open: TRUE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cursor open: FALSE');
  END IF;
END;
/


------------------------------------------------------------
-- SECTION D - cursor FOR loops + parameters
------------------------------------------------------------

-- TASK D1: roster for courses 101, 103, 110
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- one cursor, parameterized on course_id, reused for all three courses.
-- wrapped it in a little local procedure so I'm not copy-pasting the same
-- block three times - still calling the cursor FOR loop once per course
DECLARE
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
    FROM enrollments e
    JOIN students s ON s.student_id = e.student_id
    WHERE e.course_id = p_course_id
    ORDER BY e.score DESC NULLS LAST;

  v_course_name courses.course_name%TYPE;
  v_total     NUMBER;
  v_graded    NUMBER;
  v_score_sum NUMBER;

  PROCEDURE print_roster(p_course_id IN courses.course_id%TYPE) IS
  BEGIN
    SELECT course_name INTO v_course_name FROM courses WHERE course_id = p_course_id;
    DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' ===');

    v_total := 0;
    v_graded := 0;
    v_score_sum := 0;

    FOR rec IN c_roster(p_course_id) LOOP
      v_total := v_total + 1;
      IF rec.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(rec.full_name || ' - Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_score_sum := v_score_sum + rec.score;
        DBMS_OUTPUT.PUT_LINE(rec.full_name || ' - ' || rec.score || ' (' || rec.grade || ')');
      END IF;
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Students: ' || v_total || ' | Graded: ' || v_graded);
      IF v_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average graded score: ' || ROUND(v_score_sum / v_graded, 1));
      END IF;
    END IF;
  END print_roster;

BEGIN
  print_roster(101);
  print_roster(103);
  print_roster(110);
END;
/


-- TASK D2: staff earning above their own department's average
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- outer cursor FOR loop over departments, SELECT INTO grabs the count +
-- avg salary for each one. if a dept has zero staff we just print the
-- message and skip straight to the next department - otherwise open the
-- parameterized cursor with that department's own average as the cutoff
DECLARE
  CURSOR c_dept IS SELECT department_name FROM departments;

  CURSOR c_above_avg (p_department departments.department_name%TYPE, p_min_salary NUMBER) IS
    SELECT first_name, last_name, salary
    FROM employees
    WHERE department = p_department AND salary > p_min_salary
    ORDER BY salary DESC;

  v_avg_salary   NUMBER;
  v_staff_count  NUMBER;
  v_total_listed NUMBER := 0;
BEGIN
  FOR dept IN c_dept LOOP
    SELECT COUNT(*), AVG(salary) INTO v_staff_count, v_avg_salary
    FROM employees WHERE department = dept.department_name;

    DBMS_OUTPUT.PUT_LINE('--- ' || dept.department_name || ' ---');

    IF v_staff_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Department average: ' || ROUND(v_avg_salary, 2));

      FOR emp IN c_above_avg(dept.department_name, v_avg_salary) LOOP
        v_total_listed := v_total_listed + 1;
        DBMS_OUTPUT.PUT_LINE(emp.first_name || ' ' || emp.last_name || ' - ' || emp.salary
          || ' (+' || ROUND(emp.salary - v_avg_salary, 2) || ')');
      END LOOP;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed above average: ' || v_total_listed);
END;
/


------------------------------------------------------------
-- SECTION E - cursor variables (REF CURSOR)
------------------------------------------------------------

-- TASK E1 (run 1/4 - HONOURS)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
DECLARE
  v_report VARCHAR2(20) := 'HONOURS';
  v_cursor SYS_REFCURSOR;
  v_student_id students.student_id%TYPE;
  v_full_name VARCHAR2(101);
  v_gpa students.gpa%TYPE;
  v_enrollment_date students.enrollment_date%TYPE;
BEGIN
  IF v_report = 'HONOURS' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
    LOOP
      FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
      EXIT WHEN v_cursor%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || v_enrollment_date);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
  END IF;
END;
/

-- TASK E1 (run 2/4 - PROBATION)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
DECLARE
  v_report VARCHAR2(20) := 'PROBATION';
  v_cursor SYS_REFCURSOR;
  v_student_id students.student_id%TYPE;
  v_full_name VARCHAR2(101);
  v_gpa students.gpa%TYPE;
  v_enrollment_date students.enrollment_date%TYPE;
BEGIN
  IF v_report = 'HONOURS' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
    LOOP
      FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
      EXIT WHEN v_cursor%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || v_enrollment_date);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
  END IF;
END;
/

-- TASK E1 (run 3/4 - NEW_INTAKE)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
DECLARE
  v_report VARCHAR2(20) := 'NEW_INTAKE';
  v_cursor SYS_REFCURSOR;
  v_student_id students.student_id%TYPE;
  v_full_name VARCHAR2(101);
  v_gpa students.gpa%TYPE;
  v_enrollment_date students.enrollment_date%TYPE;
BEGIN
  IF v_report = 'HONOURS' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
    LOOP
      FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
      EXIT WHEN v_cursor%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || v_enrollment_date);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
  END IF;
END;
/

-- TASK E1 (run 4/4 - bad value, just to prove the ELSE branch works)
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- v_cursor never gets opened in this case so the fetch loop is skipped
DECLARE
  v_report VARCHAR2(20) := 'ARCHIVED';
  v_cursor SYS_REFCURSOR;
  v_student_id students.student_id%TYPE;
  v_full_name VARCHAR2(101);
  v_gpa students.gpa%TYPE;
  v_enrollment_date students.enrollment_date%TYPE;
BEGIN
  IF v_report = 'HONOURS' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cursor FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
    LOOP
      FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
      EXIT WHEN v_cursor%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || v_enrollment_date);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
  END IF;
END;
/


------------------------------------------------------------
-- SECTION F - FOR UPDATE / WHERE CURRENT OF
------------------------------------------------------------

-- TASK F1: curve the low scores in course 101
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- FOR UPDATE OF score, grade locks each row as we fetch it, so nobody else
-- can touch it until we COMMIT or ROLLBACK - stops two sessions from
-- curving the same row at the same time and one of them silently losing
-- their change. WHERE CURRENT OF updates exactly the row the cursor is
-- sitting on right now, no extra key lookup needed. locks come off as
-- soon as we commit or rollback (we rollback below since this is a test run)
DECLARE
  CURSOR c_low_scores IS
    SELECT student_id, score, grade
    FROM enrollments
    WHERE course_id = 101 AND score IS NOT NULL AND score < 80
    FOR UPDATE OF score, grade;

  v_old_score enrollments.score%TYPE;
  v_old_grade enrollments.grade%TYPE;
  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_curved_count NUMBER := 0;
BEGIN
  FOR rec IN c_low_scores LOOP
    v_old_score := rec.score;
    v_old_grade := rec.grade;

    v_new_score := LEAST(rec.score + 3, 100);

    v_new_grade := CASE
      WHEN v_new_score >= 90 THEN 'A'
      WHEN v_new_score >= 80 THEN 'B'
      WHEN v_new_score >= 70 THEN 'C'
      WHEN v_new_score >= 60 THEN 'D'
      ELSE 'F'
    END;

    UPDATE enrollments
    SET score = v_new_score, grade = v_new_grade
    WHERE CURRENT OF c_low_scores;

    v_curved_count := v_curved_count + 1;

    DBMS_OUTPUT.PUT_LINE('Student ' || rec.student_id || ': ' || v_old_score || ' (' || v_old_grade
      || ') -> ' || v_new_score || ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved_count);

  ROLLBACK;
END;
/


------------------------------------------------------------
-- SECTION G - combined challenge
------------------------------------------------------------

-- TASK G1: CS department course performance report
-- Rugema Bill Gates (28293) & Karengera Fred (28372)
-- outer explicit cursor over the CS courses (course_code order). inner
-- cursor c_enrollments takes p_course_id and gets driven by a cursor FOR
-- loop TWICE per course - first pass just builds up count/min/max/sum by
-- hand (no AVG/COUNT/MIN/MAX calls), then once we know the average we do
-- a second pass to list who's below it
DECLARE
  CURSOR c_cs_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM courses
    WHERE department = 'Computer Science'
    ORDER BY course_code;

  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
    FROM enrollments e
    JOIN students s ON s.student_id = e.student_id
    WHERE e.course_id = p_course_id;

  v_course c_cs_courses%ROWTYPE;

  v_enrolled_count NUMBER;
  v_graded_count   NUMBER;
  v_min_score      NUMBER;
  v_max_score      NUMBER;
  v_sum_score      NUMBER;
  v_avg_score      NUMBER;
  v_label          VARCHAR2(20);
  v_below_avg      NUMBER;

  v_courses_processed NUMBER := 0;
  v_total_below_avg   NUMBER := 0;
  v_top_course_name   courses.course_name%TYPE;
  v_top_avg NUMBER := -1;
BEGIN
  OPEN c_cs_courses;
  LOOP
    FETCH c_cs_courses INTO v_course;
    EXIT WHEN c_cs_courses%NOTFOUND;

    v_enrolled_count := 0;
    v_graded_count := 0;
    v_min_score := NULL;
    v_max_score := NULL;
    v_sum_score := 0;
    v_below_avg := 0;

    -- pass 1: build up the stats manually
    FOR rec IN c_enrollments(v_course.course_id) LOOP
      v_enrolled_count := v_enrolled_count + 1;
      IF rec.score IS NOT NULL THEN
        v_graded_count := v_graded_count + 1;
        v_sum_score := v_sum_score + rec.score;
        IF v_min_score IS NULL OR rec.score < v_min_score THEN
          v_min_score := rec.score;
        END IF;
        IF v_max_score IS NULL OR rec.score > v_max_score THEN
          v_max_score := rec.score;
        END IF;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name
      || ' (' || v_course.instructor || ') ===');
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled_count || '/' || v_course.max_students
      || ' | Graded: ' || v_graded_count);

    IF v_graded_count = 0 THEN
      v_label := 'No results yet';
      DBMS_OUTPUT.PUT_LINE(v_label);
    ELSE
      v_avg_score := v_sum_score / v_graded_count;

      v_label := CASE
        WHEN v_avg_score >= 85 THEN 'Strong'
        WHEN v_avg_score >= 75 THEN 'Satisfactory'
        ELSE 'Needs Attention'
      END;

      DBMS_OUTPUT.PUT_LINE('Min: ' || v_min_score || ' | Max: ' || v_max_score
        || ' | Avg: ' || ROUND(v_avg_score, 1) || ' | ' || v_label);

      -- pass 2: now that we know the average, flag who's below it
      FOR rec IN c_enrollments(v_course.course_id) LOOP
        IF rec.score IS NOT NULL AND rec.score < v_avg_score THEN
          v_below_avg := v_below_avg + 1;
          DBMS_OUTPUT.PUT_LINE('  Below average: ' || rec.full_name || ' (' || rec.score || ')');
        END IF;
      END LOOP;

      IF v_top_avg = -1 OR v_avg_score > v_top_avg THEN
        v_top_avg := v_avg_score;
        v_top_course_name := v_course.course_name;
      END IF;
    END IF;

    v_courses_processed := v_courses_processed + 1;
    v_total_below_avg := v_total_below_avg + v_below_avg;
  END LOOP;
  CLOSE c_cs_courses;

  DBMS_OUTPUT.PUT_LINE('=== Summary ===');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
  IF v_top_course_name IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average: ' || v_top_course_name || ' (' || ROUND(v_top_avg, 1) || ')');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below_avg);
END;
/
