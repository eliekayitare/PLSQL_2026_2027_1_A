-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing (Group Assignment)
-- Students: Klevis and [Partner Name] | IDs: 27974 and 29524
-- Schema: lecturer @ XEPDB1 (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)
-- Run the whole file in SQL Developer (F5) or SQL*Plus.
--
-- Column names assumed (adjust if your install guide differs):
--   STUDENTS    : student_id, first_name, last_name, email, gpa, enrollment_date
--   COURSES     : course_id, course_code, course_name, credits, department, instructor, max_students
--   ENROLLMENTS : student_id, course_id, score, grade, status
--   EMPLOYEES   : employee_id, first_name, last_name, salary, department_id
--   DEPARTMENTS : department_id, department_name
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

-- ############ Section A: Recap of Previous Chapters ############

-- ===========================================
-- TASK A1: Plain SQL: students with an average of 85 or above
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: List students with at least one graded enrollment and an average of 85 or more, ranked by average.
-- Full name, graded course count, rounded average, best score and rank
SELECT s.first_name || ' ' || s.last_name   AS full_name,
       COUNT(e.score)                       AS graded_courses,
       ROUND(AVG(e.score), 1)               AS avg_score,
       MAX(e.score)                         AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank   -- window function runs after GROUP BY / HAVING
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL                  -- only graded enrollments count
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85                   -- keep only students averaging 85 or more
ORDER  BY avg_rank, full_name;

-- ===========================================
-- TASK A2: PL/SQL fundamentals: course fill rate (no cursors)
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Loop over courses 101 to 115 with SELECT INTO, compute fill rate, label demand and count each label.
DECLARE
  v_code      courses.course_code%TYPE;      -- receives course_code from the SELECT INTO
  v_credits   courses.credits%TYPE;
  v_max       courses.max_students%TYPE;
  v_enrolled  PLS_INTEGER;                   -- result of COUNT(*), no table column to anchor to
  v_fill      NUMBER(6,1);                   -- fill rate in percent, 1 decimal place
  v_label     VARCHAR2(20);
  v_low       PLS_INTEGER := 0;              -- counters for each demand label
  v_moderate  PLS_INTEGER := 0;
  v_high      PLS_INTEGER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Code       Credits  Enrolled  Fill %   Label');
  DBMS_OUTPUT.PUT_LINE('---------------------------------------------------');

  FOR v_id IN 101 .. 115 LOOP                -- numeric FOR loop over the course IDs
    BEGIN
      -- Query 1 for this course: course details (exactly one row per course_id)
      SELECT course_code, credits, max_students
      INTO   v_code, v_credits, v_max
      FROM   courses
      WHERE  course_id = v_id;

      -- Query 2 for this course: number of enrolled students
      SELECT COUNT(*)
      INTO   v_enrolled
      FROM   enrollments
      WHERE  course_id = v_id;

      -- Fill rate, guarding against a zero or NULL capacity
      IF v_max IS NOT NULL AND v_max > 0 THEN
        v_fill := ROUND(v_enrolled / v_max * 100, 1);
      ELSE
        v_fill := 0;
      END IF;

      -- Label the course with a CASE expression
      v_label := CASE
                   WHEN v_fill < 20 THEN 'Low Demand'
                   WHEN v_fill < 50 THEN 'Moderate Demand'
                   ELSE 'High Demand'
                 END;

      -- Keep a running count for each label with IF statements
      IF v_label = 'Low Demand' THEN
        v_low := v_low + 1;
      ELSIF v_label = 'Moderate Demand' THEN
        v_moderate := v_moderate + 1;
      ELSE
        v_high := v_high + 1;
      END IF;

      DBMS_OUTPUT.PUT_LINE(RPAD(v_code, 10) || ' ' || LPAD(v_credits, 7) || '  ' ||
                           LPAD(v_enrolled, 8) || '  ' || LPAD(TO_CHAR(v_fill, 'FM990.0'), 6) ||
                           '   ' || v_label);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ' || v_id || ' not found');
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('---------------------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Low Demand courses      : ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses : ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses     : ' || v_high);
END;
/

-- ############ Section B: Implicit Cursors ############

-- ===========================================
-- TASK B1: Implicit cursor: SQL%FOUND and SQL%ROWCOUNT
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Mark graded Mathematics enrollments as Completed, report the result with SQL%FOUND/ROWCOUNT, then roll back.
DECLARE
  v_rows PLS_INTEGER;                        -- copy of SQL%ROWCOUNT, taken straight after the UPDATE
BEGIN
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL                   -- graded enrollments only
  AND    course_id IN (SELECT course_id
                       FROM   courses
                       WHERE  department = 'Mathematics');   -- no hardcoded course IDs

  -- Read the implicit cursor attributes immediately after the UPDATE
  IF SQL%FOUND THEN
    v_rows := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE(v_rows || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  -- COMMIT would have made the update permanent and released the locks;
  -- ROLLBACK undoes it so the database stays identical to the lab setup.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2 (Run 1: student 1050, course 999): Implicit cursor: SQL%NOTFOUND
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Delete one enrollment, report the result with SQL%NOTFOUND, then roll back. (Run 1: student 1050, course 999)
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  -- SQL%NOTFOUND is TRUE when the DELETE removed no row
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- COMMIT would have made the delete permanent; ROLLBACK restores the row.
  ROLLBACK;

  -- Why SQL%ISOPEN is always FALSE: an implicit cursor is opened, executed and closed
  -- automatically by Oracle inside the single DML statement itself. By the time the next
  -- PL/SQL statement runs, the cursor has already been closed, so SQL%ISOPEN is always FALSE.
END;
/

-- ===========================================
-- TASK B2 (Run 2: student 1050, course 105): Implicit cursor: SQL%NOTFOUND
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Delete one enrollment, report the result with SQL%NOTFOUND, then roll back. (Run 2: student 1050, course 105)
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  -- SQL%NOTFOUND is TRUE when the DELETE removed no row
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- COMMIT would have made the delete permanent; ROLLBACK restores the row.
  ROLLBACK;

  -- Why SQL%ISOPEN is always FALSE: an implicit cursor is opened, executed and closed
  -- automatically by Oracle inside the single DML statement itself. By the time the next
  -- PL/SQL statement runs, the cursor has already been closed, so SQL%ISOPEN is always FALSE.
END;
/

-- ############ Section C: Explicit Cursors and Cursor Attributes ############

-- ===========================================
-- TASK C1: Explicit cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Print the 2024-09-01 cohort with an explicit cursor (OPEN, FETCH, CLOSE) and compute the average GPA in the loop.
DECLARE
  -- Cursor: every student of the 2024-09-01 cohort, best GPA first
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC;

  v_rec     c_cohort%ROWTYPE;                -- one record that matches the cursor's columns
  v_count   PLS_INTEGER := 0;                -- number of students, counted inside the loop
  v_gpa_sum NUMBER      := 0;                -- running GPA total, used to compute the average
BEGIN
  OPEN c_cohort;                             -- run the query
  LOOP
    FETCH c_cohort INTO v_rec;               -- get the next row
    EXIT WHEN c_cohort%NOTFOUND;             -- stop when there are no more rows

    v_count   := v_count + 1;
    v_gpa_sum := v_gpa_sum + v_rec.gpa;

    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_rec.full_name || ' (' || v_rec.student_id ||
                         ') | ' || v_rec.email || ' | GPA ' || TO_CHAR(v_rec.gpa, 'FM0.0'));
  END LOOP;
  CLOSE c_cohort;                            -- always close what you open

  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || TO_CHAR(v_gpa_sum / v_count, 'FM0.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: n/a (no students)');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN                  -- close the cursor even when an error occurs
      CLOSE c_cohort;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ===========================================
-- TASK C2: Cursor attributes: %ISOPEN, %ROWCOUNT, %NOTFOUND
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Show the top 5 earners and the cursor state using %ISOPEN and %ROWCOUNT.
DECLARE
  CURSOR c_top IS
    SELECT employee_id,
           first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    ORDER  BY salary DESC;                   -- highest earners first

  v_emp c_top%ROWTYPE;

  -- Small helper so the three state lines print the same way
  PROCEDURE show_state(p_when IN VARCHAR2) IS
  BEGIN
    IF c_top%ISOPEN THEN
      DBMS_OUTPUT.PUT_LINE('Cursor state ' || p_when || ': OPEN');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Cursor state ' || p_when || ': CLOSED');
    END IF;
  END show_state;
BEGIN
  show_state('before OPEN');                 -- 1st state check: not opened yet
  OPEN c_top;
  show_state('after OPEN');                  -- 2nd state check: now open

  LOOP
    FETCH c_top INTO v_emp;
    EXIT WHEN c_top%NOTFOUND;                -- safety exit if the table has fewer than 5 rows
    -- %ROWCOUNT = number of rows fetched so far, so it numbers the lines
    DBMS_OUTPUT.PUT_LINE(c_top%ROWCOUNT || '. ' || v_emp.full_name ||
                         ' (' || v_emp.employee_id || ') | Salary ' || v_emp.salary);
    EXIT WHEN c_top%ROWCOUNT >= 5;           -- %ROWCOUNT also stops the loop at 5 rows
  END LOOP;

  -- %ROWCOUNT after the loop is the number of rows FETCHED SO FAR (5), not the number of
  -- employees in the table: the loop stopped early, so the remaining rows were never fetched.
  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after the loop: ' || c_top%ROWCOUNT);

  CLOSE c_top;
  show_state('after CLOSE');                 -- 3rd state check: closed again
EXCEPTION
  WHEN OTHERS THEN
    IF c_top%ISOPEN THEN
      CLOSE c_top;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ############ Section D: Cursor FOR Loops and Cursors with Parameters ############

-- ===========================================
-- TASK D1: Cursor with a parameter and cursor FOR loop: course roster
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Print a roster for courses 101, 103 and 110 using a parameterised cursor and cursor FOR loops.
DECLARE
  -- Parameterised cursor: the same query is reused for every course
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST, full_name;   -- highest first, ungraded last

  TYPE t_id_list IS VARRAY(3) OF courses.course_id%TYPE;
  v_ids    t_id_list := t_id_list(101, 103, 110);   -- the three courses to report on

  v_cname  courses.course_name%TYPE;
  v_total  PLS_INTEGER;                       -- students in the course
  v_graded PLS_INTEGER;                       -- students with a score
  v_sum    NUMBER;                            -- sum of graded scores
BEGIN
  FOR i IN 1 .. v_ids.COUNT LOOP
    SELECT course_name INTO v_cname FROM courses WHERE course_id = v_ids(i);

    DBMS_OUTPUT.PUT_LINE('=== Course ' || v_ids(i) || ': ' || v_cname || ' ===');
    v_total := 0;  v_graded := 0;  v_sum := 0;

    -- Cursor FOR loop: opens, fetches and closes c_roster automatically
    FOR r IN c_roster(v_ids(i)) LOOP
      v_total := v_total + 1;
      IF r.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 25) || ' Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 25) || ' ' ||
                             LPAD(TO_CHAR(r.score, 'FM990.0'), 6) || '  ' || r.grade);
      END IF;
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_total || ' | Graded: ' || v_graded ||
                           ' | Average of graded scores: ' ||
                           CASE WHEN v_graded > 0
                                THEN TO_CHAR(v_sum / v_graded, 'FM990.0')
                                ELSE 'n/a'
                           END);
    END IF;
    DBMS_OUTPUT.PUT_LINE(' ');
  END LOOP;
END;
/

-- ===========================================
-- TASK D2: Nested cursors: staff above their department average
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: List employees earning above their department average using an outer cursor and a two-parameter cursor.
DECLARE
  -- Outer cursor: every department, including those with no staff
  CURSOR c_dept IS
    SELECT department_id, department_name
    FROM   departments
    ORDER  BY department_name;

  -- Inner cursor with two parameters: employees of one department paid above a minimum
  CURSOR c_above (p_department employees.department_id%TYPE,
                  p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    WHERE  department_id = p_department
    AND    salary > p_min_salary
    ORDER  BY salary DESC;

  v_staff   PLS_INTEGER;                     -- head count of the department
  v_avg     NUMBER;                          -- average salary of the department
  v_listed  PLS_INTEGER;                     -- employees listed for this department
  v_total   PLS_INTEGER := 0;                -- employees listed across all departments
BEGIN
  FOR d IN c_dept LOOP
    -- AVG over zero rows returns NULL (not an error), COUNT returns 0
    SELECT COUNT(*), AVG(salary)
    INTO   v_staff, v_avg
    FROM   employees
    WHERE  department_id = d.department_id;

    DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');

    IF v_staff = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(v_avg, 'FM999999990.00'));
      v_listed := 0;

      -- Pass the department and its average to the parameterised cursor
      FOR e IN c_above(d.department_id, v_avg) LOOP
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(e.full_name, 25) || ' Salary ' || e.salary ||
                             ' | above average by ' || TO_CHAR(e.salary - v_avg, 'FM999999990.00'));
      END LOOP;

      IF v_listed = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  No employee earns above the average');
      END IF;
      v_total := v_total + v_listed;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total);
END;
/

-- ############ Section E: Cursor Variables ############

-- ===========================================
-- TASK E1 (Case 1: HONOURS): Cursor variable (SYS_REFCURSOR): one cursor, three reports
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Open one SYS_REFCURSOR for a different query per report type and print the rows with one common loop. (Case 1: HONOURS)
DECLARE
  v_cur     SYS_REFCURSOR;                   -- cursor variable, can point at different queries
  v_report  VARCHAR2(20) := 'HONOURS';         -- HONOURS, PROBATION or NEW_INTAKE
  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_date    students.enrollment_date%TYPE;
  v_valid   BOOLEAN := TRUE;                 -- FALSE when the report type is unknown
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

  -- Each branch opens the SAME cursor variable for a different query with the same four columns
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;
  ELSE
    v_valid := FALSE;                        -- the cursor is never opened in this case
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_valid THEN
    -- One common loop prints the rows whichever query was opened
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_id || ' | ' || RPAD(v_name, 25) ||
                           ' | GPA ' || TO_CHAR(v_gpa, 'FM0.0') ||
                           ' | Enrolled ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ===========================================
-- TASK E1 (Case 2: PROBATION): Cursor variable (SYS_REFCURSOR): one cursor, three reports
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Open one SYS_REFCURSOR for a different query per report type and print the rows with one common loop. (Case 2: PROBATION)
DECLARE
  v_cur     SYS_REFCURSOR;                   -- cursor variable, can point at different queries
  v_report  VARCHAR2(20) := 'PROBATION';         -- HONOURS, PROBATION or NEW_INTAKE
  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_date    students.enrollment_date%TYPE;
  v_valid   BOOLEAN := TRUE;                 -- FALSE when the report type is unknown
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

  -- Each branch opens the SAME cursor variable for a different query with the same four columns
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;
  ELSE
    v_valid := FALSE;                        -- the cursor is never opened in this case
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_valid THEN
    -- One common loop prints the rows whichever query was opened
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_id || ' | ' || RPAD(v_name, 25) ||
                           ' | GPA ' || TO_CHAR(v_gpa, 'FM0.0') ||
                           ' | Enrolled ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ===========================================
-- TASK E1 (Case 3: NEW_INTAKE): Cursor variable (SYS_REFCURSOR): one cursor, three reports
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Open one SYS_REFCURSOR for a different query per report type and print the rows with one common loop. (Case 3: NEW_INTAKE)
DECLARE
  v_cur     SYS_REFCURSOR;                   -- cursor variable, can point at different queries
  v_report  VARCHAR2(20) := 'NEW_INTAKE';         -- HONOURS, PROBATION or NEW_INTAKE
  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_date    students.enrollment_date%TYPE;
  v_valid   BOOLEAN := TRUE;                 -- FALSE when the report type is unknown
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

  -- Each branch opens the SAME cursor variable for a different query with the same four columns
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;
  ELSE
    v_valid := FALSE;                        -- the cursor is never opened in this case
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_valid THEN
    -- One common loop prints the rows whichever query was opened
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_id || ' | ' || RPAD(v_name, 25) ||
                           ' | GPA ' || TO_CHAR(v_gpa, 'FM0.0') ||
                           ' | Enrolled ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ===========================================
-- TASK E1 (Case 4: unknown value (XYZ)): Cursor variable (SYS_REFCURSOR): one cursor, three reports
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Open one SYS_REFCURSOR for a different query per report type and print the rows with one common loop. (Case 4: unknown value (XYZ))
DECLARE
  v_cur     SYS_REFCURSOR;                   -- cursor variable, can point at different queries
  v_report  VARCHAR2(20) := 'XYZ';         -- HONOURS, PROBATION or NEW_INTAKE
  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_date    students.enrollment_date%TYPE;
  v_valid   BOOLEAN := TRUE;                 -- FALSE when the report type is unknown
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

  -- Each branch opens the SAME cursor variable for a different query with the same four columns
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;
  ELSE
    v_valid := FALSE;                        -- the cursor is never opened in this case
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_valid THEN
    -- One common loop prints the rows whichever query was opened
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_id || ' | ' || RPAD(v_name, 25) ||
                           ' | GPA ' || TO_CHAR(v_gpa, 'FM0.0') ||
                           ' | Enrolled ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ############ Section F: FOR UPDATE and WHERE CURRENT OF ############

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF: score curve for course 101
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Apply the course 101 score curve with FOR UPDATE and WHERE CURRENT OF, then roll back.
DECLARE
  -- FOR UPDATE OF locks the selected rows so nobody else can change them while we work
  CURSOR c_curve IS
    SELECT student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    FOR UPDATE OF score, grade;

  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_curved    PLS_INTEGER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);  -- 3 extra points, never above 100

    -- Letter grade recalculated with the Assignment 2 scale
    v_new_grade := CASE
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;

    -- Update exactly the row the cursor is positioned on
    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE  CURRENT OF c_curve;

    v_curved := v_curved + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
                         TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
                         TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);

  -- FOR UPDATE protects against lost updates: other sessions cannot modify or lock these rows
  -- until we finish, so the score we read is still the score we update.
  -- The row locks are released when the transaction ends, i.e. at COMMIT or ROLLBACK.
  -- COMMIT would have made the curve permanent; ROLLBACK undoes it and releases the locks.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;                                -- also releases the locks if an error occurs
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- ############ Section G: Combined Challenge ############

-- ===========================================
-- TASK G1: Combined challenge: Computer Science course performance report
-- Student: Klevis and [Partner Name] | ID: 27974 and 29524
-- ===========================================
-- Purpose: Build the Computer Science course performance report with an outer explicit cursor and an inner parameterised cursor.
DECLARE
  -- Outer cursor: Computer Science courses in course_code order
  CURSOR c_cs IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;

  -- Inner cursor with a parameter: the enrollments of one course
  CURSOR c_enr (p_course_id enrollments.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY full_name;

  v_course      c_cs%ROWTYPE;
  v_enrolled    PLS_INTEGER;                 -- enrolled students in the current course
  v_graded      PLS_INTEGER;                 -- graded students in the current course
  v_sum         NUMBER;
  v_min         NUMBER;
  v_max         NUMBER;
  v_avg         NUMBER;
  v_label       VARCHAR2(20);
  v_names       VARCHAR2(4000);              -- names of below-average students
  v_below       PLS_INTEGER;                 -- below-average students in the current course

  v_courses     PLS_INTEGER := 0;            -- summary figures
  v_total_below PLS_INTEGER := 0;
  v_best_code   courses.course_code%TYPE;
  v_best_avg    NUMBER;
BEGIN
  OPEN c_cs;
  LOOP
    FETCH c_cs INTO v_course;
    EXIT WHEN c_cs%NOTFOUND;

    -- Reset the per-course figures
    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_min := NULL;    v_max := NULL;  v_avg := NULL;
    v_names := NULL;  v_below := 0;

    -- PASS 1: count students and gather min, max and sum of the graded scores
    FOR r IN c_enr(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        IF v_min IS NULL OR r.score < v_min THEN v_min := r.score; END IF;
        IF v_max IS NULL OR r.score > v_max THEN v_max := r.score; END IF;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN
      v_avg := v_sum / v_graded;             -- average computed from the loop totals
    END IF;

    -- Label the course
    v_label := CASE
                 WHEN v_graded = 0  THEN 'No results yet'
                 WHEN v_avg >= 85   THEN 'Strong'
                 WHEN v_avg >= 75   THEN 'Satisfactory'
                 ELSE 'Needs Attention'
               END;

    -- PASS 2: the average is now known, so list the students scoring below it
    IF v_graded > 0 THEN
      FOR r IN c_enr(v_course.course_id) LOOP
        IF r.score IS NOT NULL AND r.score < v_avg THEN
          v_below := v_below + 1;
          IF v_names IS NULL THEN
            v_names := r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
          ELSE
            v_names := v_names || ', ' || r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
          END IF;
        END IF;
      END LOOP;
    END IF;

    -- Print the report block for this course
    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('  Instructor : ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled   : ' || v_enrolled || ' / ' || v_course.max_students);
    DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Min / Max / Avg : ' || TO_CHAR(v_min, 'FM990.0') || ' / ' ||
                           TO_CHAR(v_max, 'FM990.0') || ' / ' || TO_CHAR(v_avg, 'FM990.00'));
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Min / Max / Avg : n/a');
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label      : ' || v_label);
    DBMS_OUTPUT.PUT_LINE('  Below average (' || v_below || '): ' || NVL(v_names, 'none'));
    DBMS_OUTPUT.PUT_LINE(' ');

    -- Update the running summary figures
    v_courses     := v_courses + 1;
    v_total_below := v_total_below + v_below;
    IF v_graded > 0 AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg  := v_avg;
      v_best_code := v_course.course_code;
    END IF;
  END LOOP;
  CLOSE c_cs;

  -- Final summary
  DBMS_OUTPUT.PUT_LINE('=== SUMMARY ===');
  DBMS_OUTPUT.PUT_LINE('Courses processed          : ' || v_courses);
  IF v_best_code IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average course     : none (no graded scores)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average course     : ' || v_best_code ||
                         ' (' || TO_CHAR(v_best_avg, 'FM990.00') || ')');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Below-average students     : ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_cs%ISOPEN THEN                      -- close the outer cursor if an error occurs
      CLOSE c_cs;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
