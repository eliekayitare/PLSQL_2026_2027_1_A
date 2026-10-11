-- ===========================================
-- TASK A1: SQL Recap
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- A1: List students with at least one graded enrollment, showing full
-- name, number of graded courses, average score (1 dp), highest score
-- and a rank by average score, keeping only students averaging 85+.
-- WHERE filters to graded rows before grouping, HAVING filters the
-- averaged groups afterward, and RANK() OVER (...) assigns rank 1 to
-- the highest average, with ties sharing a rank (next rank skips).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS avg_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals (no cursors)
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_code   courses.course_code%TYPE;
  v_credits       courses.credits%TYPE;
  v_max_students  courses.max_students%TYPE;
  v_enrolled      NUMBER;
  v_fill_rate     NUMBER;
  v_demand_label  VARCHAR2(20);

  v_low_count      NUMBER := 0;
  v_moderate_count NUMBER := 0;
  v_high_count     NUMBER := 0;
BEGIN
  FOR v_course_id IN 101..115 LOOP
    SELECT course_code, credits, max_students
    INTO   v_course_code, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = v_course_id;

    SELECT COUNT(*)
    INTO   v_enrolled
    FROM   enrollments
    WHERE  course_id = v_course_id;

    v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);

    CASE
      WHEN v_fill_rate < 20 THEN v_demand_label := 'Low Demand';
      WHEN v_fill_rate < 50 THEN v_demand_label := 'Moderate Demand';
      ELSE v_demand_label := 'High Demand';
    END CASE;

    IF v_demand_label = 'Low Demand' THEN
      v_low_count := v_low_count + 1;
    END IF;

    IF v_demand_label = 'Moderate Demand' THEN
      v_moderate_count := v_moderate_count + 1;
    END IF;

    IF v_demand_label = 'High Demand' THEN
      v_high_count := v_high_count + 1;
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
                          ' | Enrolled: ' || v_enrolled ||
                          ' | Fill Rate: ' || v_fill_rate || '% | ' || v_demand_label);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
  DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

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
  -- COMMIT would have made the status change permanent in the database;
  -- ROLLBACK undoes it instead, so the data matches the lab setup again.
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE := 999;  -- change to 105 for the second run
BEGIN
  DELETE FROM enrollments
  WHERE student_id = v_student_id
  AND   course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  ROLLBACK;
  -- SQL%ISOPEN always returns FALSE for the implicit cursor because
  -- Oracle opens it, executes the statement, and closes it again
  -- automatically, all within that single statement. By the time your
  -- code can even check %ISOPEN, the cursor is already closed, so it
  -- can never be seen as open from PL/SQL.
END;
/

-- ===========================================
-- TASK C1: OPEN, FETCH, CLOSE with %ROWTYPE
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_cohort IS
    SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
    FROM students
    WHERE enrollment_date = DATE '2024-09-01'
    ORDER BY gpa DESC;

  v_student    c_cohort%ROWTYPE;
  v_count      NUMBER := 0;
  v_gpa_total  NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_student;
    EXIT WHEN c_cohort%NOTFOUND;

    v_count     := v_count + 1;
    v_gpa_total := v_gpa_total + v_student.gpa;

    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name || ' (' || v_student.student_id ||
                          ') | ' || v_student.email || ' | GPA ' || v_student.gpa);
  END LOOP;
  CLOSE c_cohort;

  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Average GPA: ' || ROUND(v_gpa_total / v_count, 2));
END;
/

-- ===========================================
-- TASK C2: Cursor Attributes
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_top_earners IS
    SELECT first_name, last_name, salary
    FROM employees
    ORDER BY salary DESC;

  v_employee c_top_earners%ROWTYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before OPEN, %ISOPEN: ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

  OPEN c_top_earners;
  DBMS_OUTPUT.PUT_LINE('After OPEN, %ISOPEN: ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

  LOOP
    FETCH c_top_earners INTO v_employee;
    EXIT WHEN c_top_earners%NOTFOUND OR c_top_earners%ROWCOUNT > 5;

    DBMS_OUTPUT.PUT_LINE(c_top_earners%ROWCOUNT || '. ' || v_employee.first_name || ' ' ||
                          v_employee.last_name || ' - RWF ' || v_employee.salary);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_top_earners%ROWCOUNT);
  -- %ROWCOUNT after the loop is not the number of employees in the table
  -- because the loop stopped itself at 5 fetches (once %ROWCOUNT exceeded
  -- 5), never fetching through the remaining employees, so it only
  -- reflects how many rows were actually fetched, not the table's size.

  CLOSE c_top_earners;
  DBMS_OUTPUT.PUT_LINE('After CLOSE, %ISOPEN: ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK D1: Course Roster
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_roster (p_course_id NUMBER) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM enrollments e
    JOIN students s ON s.student_id = e.student_id
    WHERE e.course_id = p_course_id
    ORDER BY e.score DESC NULLS LAST;

  v_course_name courses.course_name%TYPE;
  v_total       NUMBER;
  v_graded      NUMBER;
  v_score_sum   NUMBER;
BEGIN
  FOR v_course_id IN (SELECT course_id FROM courses WHERE course_id IN (101, 103, 110) ORDER BY course_id) LOOP

    SELECT course_name INTO v_course_name FROM courses WHERE course_id = v_course_id.course_id;

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' ===');

    v_total     := 0;
    v_graded    := 0;
    v_score_sum := 0;

    FOR v_row IN c_roster(v_course_id.course_id) LOOP
      v_total := v_total + 1;

      IF v_row.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | Not graded');
      ELSE
        v_graded    := v_graded + 1;
        v_score_sum := v_score_sum + v_row.score;
        DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | ' || v_row.score || ' | ' || v_row.grade);
      END IF;
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Students: ' || v_total || ' | Graded: ' || v_graded ||
                            ' | Avg Score: ' || CASE WHEN v_graded > 0 THEN ROUND(v_score_sum / v_graded, 1) ELSE NULL END);
    END IF;

    DBMS_OUTPUT.PUT_LINE(' ');
  END LOOP;
END;
/

-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_above_avg (p_department VARCHAR2, p_min_salary NUMBER) IS
    SELECT first_name || ' ' || last_name AS full_name, salary
    FROM employees
    WHERE department = p_department
    AND   salary > p_min_salary
    ORDER BY salary DESC;

  v_dept_avg       NUMBER;
  v_staff_count    NUMBER;
  v_total_listed   NUMBER := 0;
BEGIN
  FOR v_dept IN (SELECT department_name FROM departments ORDER BY department_name) LOOP

    SELECT AVG(salary) INTO v_dept_avg
    FROM employees
    WHERE department = v_dept.department_name;

    DBMS_OUTPUT.PUT_LINE('=== ' || v_dept.department_name || ' (avg: ' ||
                          NVL(ROUND(v_dept_avg, 2), 0) || ') ===');

    v_staff_count := 0;

    IF v_dept_avg IS NOT NULL THEN
      FOR v_emp IN c_above_avg(v_dept.department_name, v_dept_avg) LOOP
        v_staff_count  := v_staff_count + 1;
        v_total_listed := v_total_listed + 1;
        DBMS_OUTPUT.PUT_LINE(v_emp.full_name || ' | RWF ' || v_emp.salary ||
                              ' | +' || ROUND(v_emp.salary - v_dept_avg, 2) || ' above average');
      END LOOP;
    END IF;

    IF v_staff_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No staff in this department');
    END IF;

    DBMS_OUTPUT.PUT_LINE(' ');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);
END;
/

-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- Tested with v_report = 'HONOURS': 17 rows (GPA >= 3.7), matches the
-- Assignment 1 A3 Honors group. Still to test: 'PROBATION',
-- 'NEW_INTAKE', and an invalid value (e.g. 'XYZ') before the report.

SET SERVEROUTPUT ON

DECLARE
  v_cursor  SYS_REFCURSOR;
  v_report  VARCHAR2(20) := 'HONOURS';  -- change to 'PROBATION', 'NEW_INTAKE', or anything else to test

  v_student_id      students.student_id%TYPE;
  v_full_name       VARCHAR2(100);
  v_gpa             students.gpa%TYPE;
  v_enrollment_date students.enrollment_date%TYPE;
  v_row_count       NUMBER;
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
    DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');

    LOOP
      FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
      EXIT WHEN v_cursor%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                            v_gpa || ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'DD-MON-YY'));
    END LOOP;

    v_row_count := v_cursor%ROWCOUNT;
    CLOSE v_cursor;

    DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_row_count);
  END IF;
END;
/

-- ===========================================
-- TASK F1: Score Curve for Introduction to Programming
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_low_scores IS
    SELECT enrollment_id, student_id, score, grade
    FROM enrollments
    WHERE course_id = 101
    AND   score IS NOT NULL
    AND   score < 80
    FOR UPDATE OF score, grade;

  v_old_score NUMBER;
  v_new_score NUMBER;
  v_old_grade VARCHAR2(2);
  v_new_grade VARCHAR2(2);
  v_count     NUMBER := 0;
BEGIN
  FOR v_row IN c_low_scores LOOP
    v_old_score := v_row.score;
    v_old_grade := v_row.grade;

    v_new_score := LEAST(v_row.score + 3, 100);

    CASE
      WHEN v_new_score >= 90 THEN v_new_grade := 'A';
      WHEN v_new_score >= 80 THEN v_new_grade := 'B';
      WHEN v_new_score >= 70 THEN v_new_grade := 'C';
      WHEN v_new_score >= 60 THEN v_new_grade := 'D';
      ELSE v_new_grade := 'F';
    END CASE;

    UPDATE enrollments
    SET    score = v_new_score, grade = v_new_grade
    WHERE  CURRENT OF c_low_scores;

    DBMS_OUTPUT.PUT_LINE('Student ' || v_row.student_id || ': ' || v_old_score || ' (' || v_old_grade ||
                          ') -> ' || v_new_score || ' (' || v_new_grade || ')');

    v_count := v_count + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);

  ROLLBACK;
  -- FOR UPDATE locks the selected rows as soon as the cursor opens, so no
  -- other session can modify or delete them while this block processes
  -- and updates them via WHERE CURRENT OF, preventing a race condition.
  -- The row locks are released when the transaction ends, here that's
  -- the ROLLBACK (a COMMIT would release them too).
END;
/

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_cs_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM courses
    WHERE department = 'Computer Science'
    ORDER BY course_code;

  CURSOR c_enrollments (p_course_id NUMBER) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
    FROM enrollments e
    JOIN students s ON s.student_id = e.student_id
    WHERE e.course_id = p_course_id;

  v_course        c_cs_courses%ROWTYPE;

  v_enrolled      NUMBER;
  v_graded        NUMBER;
  v_min_score     NUMBER;
  v_max_score     NUMBER;
  v_score_sum     NUMBER;
  v_avg_score     NUMBER;
  v_label         VARCHAR2(20);

  v_course_count      NUMBER := 0;
  v_best_course_name  VARCHAR2(100);
  v_best_avg          NUMBER := -1;
  v_total_below_avg   NUMBER := 0;
BEGIN
  OPEN c_cs_courses;
  LOOP
    FETCH c_cs_courses INTO v_course;
    EXIT WHEN c_cs_courses%NOTFOUND;

    v_enrolled  := 0;
    v_graded    := 0;
    v_min_score := NULL;
    v_max_score := NULL;
    v_score_sum := 0;

    FOR v_row IN c_enrollments(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;

      IF v_row.score IS NOT NULL THEN
        v_graded    := v_graded + 1;
        v_score_sum := v_score_sum + v_row.score;

        IF v_min_score IS NULL OR v_row.score < v_min_score THEN
          v_min_score := v_row.score;
        END IF;
        IF v_max_score IS NULL OR v_row.score > v_max_score THEN
          v_max_score := v_row.score;
        END IF;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN
      v_avg_score := ROUND(v_score_sum / v_graded, 1);
    ELSE
      v_avg_score := NULL;
    END IF;

    CASE
      WHEN v_avg_score IS NULL THEN v_label := 'No results yet';
      WHEN v_avg_score >= 85 THEN v_label := 'Strong';
      WHEN v_avg_score >= 75 THEN v_label := 'Satisfactory';
      ELSE v_label := 'Needs Attention';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
    DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded || ' | Min: ' || NVL(TO_CHAR(v_min_score), 'N/A') ||
                          ' | Max: ' || NVL(TO_CHAR(v_max_score), 'N/A') || ' | Avg: ' || NVL(TO_CHAR(v_avg_score), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);

    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Below average:');
      FOR v_row IN c_enrollments(v_course.course_id) LOOP
        IF v_row.score IS NOT NULL AND v_row.score < v_avg_score THEN
          DBMS_OUTPUT.PUT_LINE('  - ' || v_row.full_name || ' (' || v_row.score || ')');
          v_total_below_avg := v_total_below_avg + 1;
        END IF;
      END LOOP;
    END IF;

    DBMS_OUTPUT.PUT_LINE(' ');

    v_course_count := v_course_count + 1;
    IF v_avg_score IS NOT NULL AND v_avg_score > v_best_avg THEN
      v_best_avg         := v_avg_score;
      v_best_course_name := v_course.course_name;
    END IF;

  END LOOP;
  CLOSE c_cs_courses;

  DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);
  DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_best_course_name || ' (' || v_best_avg || ')');
  DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below_avg);
END;
/