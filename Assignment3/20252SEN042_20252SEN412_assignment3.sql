-- =========================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 3
-- Schema: LECTURER
-- Group IDs: 20252SEN042 and 20252SEN412
-- =========================================================

-- =========================================================
-- Task A1: Plain SQL - High-Achieving Students
-- =========================================================
-- PURPOSE:
-- Display students who have an average score of at least 85
-- across their graded enrollments.
-- COUNT(e.score) counts graded enrollments.
-- AVG(e.score) calculates each student's average score.
-- ROUND(..., 1) rounds the average to one decimal place.
-- MAX(e.score) finds the highest score for each student.
-- RANK() ranks qualifying students by average score.
-- WHERE excludes enrollments without a score.
-- HAVING filters students whose average score is at least 85.
-- ORDER BY displays the highest-ranked students first.

SET SERVEROUTPUT ON SIZE UNLIMITED

SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS avg_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank
FROM students s
JOIN enrollments e
    ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
HAVING AVG(e.score) >= 85
ORDER BY
    avg_rank,
    full_name;



-- Task A2: PL/SQL Fundamentals - Numeric FOR Loop, SELECT INTO,
--          CASE and IF
-- PURPOSE:
-- Examine courses with IDs from 101 to 115.
-- Display each course's code, credits, enrolled students,
-- fill rate and demand classification.
-- %TYPE declares variables using the data types of table columns.
-- The numeric FOR loop processes course IDs from 101 to 115.
-- SELECT INTO retrieves information for one course at a time.
-- CASE classifies courses according to their fill rate.
-- IF and ELSIF count the courses in each demand category.
-- DBMS_OUTPUT.PUT_LINE displays the results.


DECLARE
    -- Variables use the data types of their corresponding columns.
    v_course_code  courses.course_code%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;

    -- Variables for enrollment calculations and classification.
    v_enrolled     PLS_INTEGER;
    v_fill_rate    NUMBER(6,1);
    v_label        VARCHAR2(20);

    -- Counters for each demand category.
    v_low          PLS_INTEGER := 0;
    v_moderate     PLS_INTEGER := 0;
    v_high         PLS_INTEGER := 0;

BEGIN
    -- Process course IDs 101 through 115.
    FOR i IN 101 .. 115 LOOP
        BEGIN
            -- Retrieve the course details and its enrollment count.
            -- The subquery counts all enrollments for this course.
            SELECT c.course_code,
                   c.credits,
                   c.max_students,
                   (SELECT COUNT(*)
                    FROM enrollments e
                    WHERE e.course_id = c.course_id)
            INTO   v_course_code,
                   v_credits,
                   v_max_students,
                   v_enrolled
            FROM courses c
            WHERE c.course_id = i;

            -- Calculate the fill rate.
            -- If the course has no defined capacity, avoid division by zero.
            IF NVL(v_max_students, 0) = 0 THEN
                v_fill_rate := 0;
            ELSE
                v_fill_rate :=
                    ROUND((v_enrolled / v_max_students) * 100, 1);
            END IF;

            -- Classify the course based on its fill rate.
            v_label := CASE
                WHEN v_fill_rate < 20
                    THEN 'Low Demand'
                WHEN v_fill_rate < 50
                    THEN 'Moderate Demand'
                ELSE 'High Demand'
            END;

            -- Count the number of courses in each category.
            IF v_label = 'Low Demand' THEN
                v_low := v_low + 1;
            ELSIF v_label = 'Moderate Demand' THEN
                v_moderate := v_moderate + 1;
            ELSE
                v_high := v_high + 1;
            END IF;

            -- Display the details of the current course.
            DBMS_OUTPUT.PUT_LINE(
                v_course_code
                || ' | Credits: ' || v_credits
                || ' | Enrolled: ' || v_enrolled
                || ' | Fill Rate: '
                || TO_CHAR(v_fill_rate, 'FM990.0')
                || '% | ' || v_label
            );

        EXCEPTION
            -- Handle a course ID that does not exist.
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Course ' || i || ' does not exist - skipped'
                );
        END;
    END LOOP;

    -- Display the final totals for all three categories.
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high);

END;
/


-- ===========================================
-- Task B1: Implicit Cursors - SQL%ROWCOUNT and SQL%FOUND
-- =========================================================
-- PURPOSE:
-- Update the status of every graded enrollment belonging to a
-- course offered by the Mathematics department.
-- A subquery identifies the Mathematics courses without hardcoding
-- their course IDs.
-- SQL%ROWCOUNT returns the number of enrollments affected by the UPDATE.
-- SQL%FOUND checks whether the UPDATE affected at least one row.
-- IF and ELSE display the appropriate result.
-- ROLLBACK restores the original database state after the test.
-- DBMS_OUTPUT.PUT_LINE displays the results.

DECLARE
    -- Store the number of enrollments updated.
    v_rows_updated PLS_INTEGER;
BEGIN
    -- Update graded enrollments for Mathematics courses.
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    -- Capture the number of rows affected by the UPDATE.
    v_rows_updated := SQL%ROWCOUNT;

    -- Check whether the UPDATE affected any rows.
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            v_rows_updated || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- Restore the original database state for the next task.
    -- COMMIT would make the changes permanent.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- ===========================================
-- Task B2: Implicit Cursors - SQL%NOTFOUND
-- ===========================================
-- PURPOSE:
-- Delete an enrollment using both the student ID and course ID.
-- Variables store the student ID and course ID being checked.
-- DELETE removes the enrollment only when both IDs match.
-- SQL%NOTFOUND checks whether the DELETE affected zero rows.
-- IF and ELSE display whether an enrollment was found.
-- The block is tested with two course IDs: 999 and 105.
-- ROLLBACK restores the original database state after each test.
-- SQL%ISOPEN always returns FALSE for implicit cursors because
-- Oracle automatically manages their opening and closing.
-- DBMS_OUTPUT.PUT_LINE displays the results.

-- Run 1: student 1050, course 999
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student '
            || v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    -- COMMIT would make the deletion permanent.
    ROLLBACK;
END;
/

-- Run 2: student 1050, course 105
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student '
            || v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    -- COMMIT would make the deletion permanent.
    ROLLBACK;
END;
/

-- Task C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- ===========================================
-- PURPOSE:
-- Retrieve students enrolled in the cohort dated 1 September 2024.
-- The explicit cursor selects each student's ID, full name, email
-- and GPA, ordered from the highest GPA to the lowest.
-- %ROWTYPE declares a record that stores one fetched student row.
-- OPEN activates the cursor, and FETCH retrieves students one at a time.
-- EXIT WHEN cursor_name%NOTFOUND stops the loop when no rows remain.
-- A counter numbers the students, while variables calculate the
-- total number of students and the sum of their GPAs.
-- The average GPA is calculated inside the loop without using AVG.
-- CLOSE releases the cursor after all students have been processed.
-- DBMS_OUTPUT.PUT_LINE displays the student list and final summary.

-- Explicit cursor over the 2024-09-01 cohort, driven by OPEN / FETCH / CLOSE.
-- A cursor FOR loop is deliberately NOT used because the task requires the
-- manual cursor lifecycle.
-- ===========================================

DECLARE
    -- Full name is built in the query so the record gets a full_name field.
    CURSOR c_students IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM   students
        WHERE  enrollment_date = DATE '2024-09-01'
        ORDER  BY gpa DESC;

    -- One record that mirrors the cursor's columns.
    v_student c_students%ROWTYPE;

    v_count   PLS_INTEGER := 0;   -- students listed (also the line number)
    v_gpa_sum NUMBER := 0;        -- running total, so AVG is not needed
    v_avg_gpa NUMBER;
BEGIN
    OPEN c_students;
    LOOP
        FETCH c_students INTO v_student;
        EXIT WHEN c_students%NOTFOUND;   -- leave after the last row

        v_count   := v_count + 1;
        v_gpa_sum := v_gpa_sum + NVL(v_student.gpa, 0);

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' || v_student.full_name
            || ' (' || v_student.student_id || ') | '
            || v_student.email
            || ' | GPA ' || TO_CHAR(v_student.gpa, 'FM990.0'));
    END LOOP;
    CLOSE c_students;

    IF v_count > 0 THEN
        v_avg_gpa := v_gpa_sum / v_count;
        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('Average GPA: ' || TO_CHAR(v_avg_gpa, 'FM990.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total students: 0');
        DBMS_OUTPUT.PUT_LINE('Average GPA: N/A');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        -- Close the cursor if the error happened while it was open.
        IF c_students%ISOPEN THEN
            CLOSE c_students;
        END IF;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/


-- =========================================================
-- Task C2: Explicit Cursor Attributes
-- =========================================================
-- PURPOSE:
-- Retrieve employees ordered from the highest salary to the lowest.
-- An explicit cursor provides the employee records one at a time.
-- %ISOPEN checks whether the cursor is currently open or closed.
-- OPEN activates the cursor, and FETCH retrieves employee records.
-- %ROWCOUNT counts the number of rows fetched so far.
-- %ROWCOUNT is used to number the output and stop after five employees.
-- The value of %ROWCOUNT is displayed before the cursor is closed.
-- After CLOSE, %ISOPEN confirms that the cursor is no longer open.
-- The final row count represents fetched rows, not all employees
-- in the table, because the loop stops after the top five earners.
-- DBMS_OUTPUT.PUT_LINE displays the employee details and cursor states.

DECLARE
  CURSOR c_emp IS
    SELECT employee_id,
           first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    ORDER  BY salary DESC, employee_id;

  v_emp c_emp%ROWTYPE;

  -- Small helper so the three state prints look the same.
  PROCEDURE show_state(p_when IN VARCHAR2, p_is_open IN BOOLEAN) IS
  BEGIN
    IF p_is_open THEN
      DBMS_OUTPUT.PUT_LINE(p_when || ': cursor is OPEN');
    ELSE
      DBMS_OUTPUT.PUT_LINE(p_when || ': cursor is CLOSED');
    END IF;
  END show_state;
BEGIN
  show_state('Before OPEN', c_emp%ISOPEN);   -- FALSE: not opened yet
  OPEN c_emp;
  show_state('After OPEN ', c_emp%ISOPEN);   -- TRUE

  LOOP
    FETCH c_emp INTO v_emp;
    EXIT WHEN c_emp%NOTFOUND;                -- also protects if fewer than 5 rows
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.full_name
      || ' - salary ' || v_emp.salary);
    EXIT WHEN c_emp%ROWCOUNT = 5;            -- top 5 reached
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
  CLOSE c_emp;
  show_state('After CLOSE', c_emp%ISOPEN);   -- FALSE again
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN
      CLOSE c_emp;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- =========================================================
-- Task D1: Cursor FOR Loop with a Parameter
-- =========================================================
-- PURPOSE:
-- Display student rosters for courses 101, 103 and 110.
-- A parameterized cursor receives a course ID and retrieves the
-- students enrolled in that course, including their scores and grades.
-- ORDER BY sorts graded students from the highest score to the lowest,
-- placing students without scores at the end.
-- A cursor FOR loop processes each student without requiring
-- manual OPEN, FETCH and CLOSE statements.
-- IF checks whether a student's score is NULL and displays
-- 'Not graded' when no score is available.
-- Counters track the total number of students and graded students.
-- Variables calculate the average of graded scores only.
-- If a course has no students, the block displays an appropriate message.
-- DBMS_OUTPUT.PUT_LINE displays each roster and its summary.

DECLARE
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST, s.last_name, s.first_name;

  TYPE t_id_tab IS TABLE OF courses.course_id%TYPE;
  v_ids         t_id_tab := t_id_tab(101, 103, 110);

  v_course_name courses.course_name%TYPE;
  v_total       PLS_INTEGER;
  v_graded      PLS_INTEGER;
  v_score_sum   NUMBER;
BEGIN
  FOR i IN 1 .. v_ids.COUNT LOOP
    v_total := 0;  v_graded := 0;  v_score_sum := 0;

    BEGIN
      SELECT course_name INTO v_course_name
      FROM   courses WHERE course_id = v_ids(i);   -- PK lookup: one row
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_course_name := '(unknown course)';
    END;

    DBMS_OUTPUT.PUT_LINE('=== Course ' || v_ids(i) || ': ' || v_course_name || ' ===');

    FOR r IN c_roster(v_ids(i)) LOOP
      v_total := v_total + 1;
      IF r.score IS NOT NULL THEN
        v_graded    := v_graded + 1;
        v_score_sum := v_score_sum + r.score;
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | score: '
          || TO_CHAR(r.score, 'FM990.00') || ' | grade: ' || NVL(r.grade, '-'));
      ELSE
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | Not graded');
      END IF;
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_total || ' | Graded: ' || v_graded
        || ' | Average of graded scores: '
        || CASE WHEN v_graded > 0 THEN TO_CHAR(ROUND(v_score_sum / v_graded, 2), 'FM990.00')
                ELSE 'n/a' END);
    END IF;
  END LOOP;
END;
/

-- =========================================================
-- Task D2: Parameterized Cursor - Staff Above Department Average
-- =========================================================
-- PURPOSE:
-- Examine employees in each department and identify those earning
-- more than their department's average salary.
-- An outer cursor FOR loop processes every department.
-- The average salary is calculated separately for each department.
-- A parameterized cursor receives the department identifier and
-- its average salary as parameters.
-- The inner cursor returns employees whose salaries are above
-- the supplied departmental average.
-- Each employee's salary and the amount above the average are displayed.
-- Departments without employees display 'No staff in this department'.
-- A counter tracks the total number of employees listed across
-- all departments.
-- DBMS_OUTPUT.PUT_LINE displays the departmental results and final total.

DECLARE
  CURSOR c_dept IS
    SELECT department_id, department_name
    FROM   departments
    ORDER  BY department_id;

  CURSOR c_above (p_department employees.department%TYPE,
                  p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name, salary
    FROM   employees
    WHERE  department = p_department
    AND    salary > p_min_salary
    ORDER  BY salary DESC, employee_id;

  v_staff_count PLS_INTEGER;
  v_avg_salary  NUMBER;
  v_listed      PLS_INTEGER;      -- employees listed in the current department
  v_grand_total PLS_INTEGER := 0; -- employees listed across all departments
BEGIN
  FOR d IN c_dept LOOP
    -- Aggregate without GROUP BY always returns exactly one row, so SELECT INTO is safe.
    SELECT COUNT(*), AVG(salary)
    INTO   v_staff_count, v_avg_salary
    FROM   employees
    WHERE  department = d.department_name;

    DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');

    IF v_staff_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(v_avg_salary, 'FM999990.00'));
      v_listed := 0;
      FOR e IN c_above(d.department_name, v_avg_salary) LOOP
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || e.full_name || ' | salary: ' || e.salary
          || ' | above average by ' || TO_CHAR(e.salary - v_avg_salary, 'FM999990.00'));
      END LOOP;
      IF v_listed = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  No employee earns above the department average');
      END IF;
      v_grand_total := v_grand_total + v_listed;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_grand_total);
END;
/


-- =========================================================
-- Task E1: Cursor Variables - One Cursor, Three Reports
-- =========================================================
-- PURPOSE:
-- Generate different student reports using one SYS_REFCURSOR variable.
-- The v_report variable determines which report should be generated.
-- IF and ELSIF select the appropriate query for each report type.
-- HONOURS lists students with a GPA of 3.7 or above.
-- PROBATION lists students with a GPA below 3.0.
-- NEW_INTAKE lists students enrolled on or after 1 September 2024.
-- Each query returns the same columns: student ID, full name,
-- GPA and enrollment date, allowing one common fetch loop.
-- The cursor variable is opened for the selected query.
-- FETCH retrieves each row, and a counter tracks the displayed rows.
-- An unknown report type displays 'Unknown report type' without
-- opening the cursor.
-- The cursor's %ROWCOUNT attribute reports the number of rows fetched.
-- CLOSE releases the cursor after processing a valid report.
-- DBMS_OUTPUT.PUT_LINE displays the report and its row count.

DECLARE
  v_cur     SYS_REFCURSOR;
  v_report  VARCHAR2(20);

  TYPE t_tests IS TABLE OF VARCHAR2(20);
  v_tests   t_tests := t_tests('HONOURS', 'PROBATION', 'NEW_INTAKE', 'BOGUS');

  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_enroll  students.enrollment_date%TYPE;
BEGIN
  FOR i IN 1 .. v_tests.COUNT LOOP
    v_report := v_tests(i);
    DBMS_OUTPUT.PUT_LINE('===== Report: ' || v_report || ' =====');

    IF v_report = 'HONOURS' THEN
      OPEN v_cur FOR
        SELECT student_id,
               first_name || ' ' || last_name,
               gpa,
               enrollment_date
        FROM students
        WHERE gpa >= 3.7
        ORDER BY gpa DESC, student_id;

    ELSIF v_report = 'PROBATION' THEN
      OPEN v_cur FOR
        SELECT student_id,
               first_name || ' ' || last_name,
               gpa,
               enrollment_date
        FROM students
        WHERE gpa < 3.0
        ORDER BY gpa ASC, student_id;

    ELSIF v_report = 'NEW_INTAKE' THEN
      OPEN v_cur FOR
        SELECT student_id,
               first_name || ' ' || last_name,
               gpa,
               enrollment_date
        FROM students
        WHERE enrollment_date >= DATE '2024-09-01'
        ORDER BY enrollment_date DESC, student_id;

    ELSE
      DBMS_OUTPUT.PUT_LINE('Unknown report type');
      CONTINUE;
    END IF;

    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_enroll;
      EXIT WHEN v_cur%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE(
        v_id || ' | ' || v_name || ' | GPA ' ||
        TO_CHAR(v_gpa, 'FM990D00') || ' | enrolled ' ||
        TO_CHAR(v_enroll, 'YYYY-MM-DD')
      );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rows fetched: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END LOOP;

EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/

-- =========================================================
-- Task F1: FOR UPDATE and WHERE CURRENT OF
-- =========================================================
-- PURPOSE:
-- Apply a score adjustment to graded enrollments in course 101
-- when the original score is below 80.
-- An explicit cursor selects the eligible enrollment records.
-- FOR UPDATE OF score, grade locks the selected rows for updating.
-- A cursor FOR loop processes each eligible enrollment.
-- Each score receives three extra points, without exceeding 100.
-- CASE recalculates the letter grade using the specified grading scale.
-- WHERE CURRENT OF updates the exact row currently fetched by the cursor.
-- A counter records the number of enrollments adjusted.
-- The original and updated scores and grades are displayed for comparison.
-- ROLLBACK reverses all score and grade changes after testing.
-- COMMIT would make the changes permanent instead.
-- Row locks are released when the transaction ends with COMMIT or ROLLBACK.
-- DBMS_OUTPUT.PUT_LINE displays each change and the final count.

DECLARE
  CURSOR c_curve IS
    SELECT student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    ORDER  BY enrollment_id
    FOR UPDATE OF score, grade;

  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_curved    PLS_INTEGER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);      -- +3 points, capped at 100
    v_new_grade := CASE
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;

    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE CURRENT OF c_curve;                    -- updates exactly the fetched row

    v_curved := v_curved + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': '
      || r.score || ' (' || NVL(r.grade, '-') || ') -> '
      || v_new_score || ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);
  ROLLBACK;                                      -- also releases the row locks
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- =========================================================
-- Task G1: Combined Challenge - Computer Science Course Performance
-- =========================================================
-- PURPOSE:
-- Generate a performance report for every course in the
-- Computer Science department.
-- An explicit outer cursor retrieves courses in course-code order.
-- OPEN, FETCH and CLOSE control the processing of the outer cursor.
-- An inner parameterized cursor retrieves enrollments for the
-- current course and processes them with a cursor FOR loop.
-- Variables and counters calculate enrollment totals, graded totals,
-- minimum scores, maximum scores and average scores inside the loops.
-- CASE classifies each course as Strong, Satisfactory,
-- Needs Attention or No results yet.
-- Students scoring below the course average are identified and displayed.
-- Additional variables track the number of courses processed,
-- the course with the highest average score and the total number
-- of students scoring below their course average.
-- No separate aggregate query is used to calculate the report figures.
-- DBMS_OUTPUT.PUT_LINE displays each course report and the final summary.

DECLARE
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;

  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY s.last_name, s.first_name;

  v_course c_courses%ROWTYPE;

  TYPE t_name_tab  IS TABLE OF VARCHAR2(100) INDEX BY PLS_INTEGER;
  TYPE t_score_tab IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;
  v_names  t_name_tab;
  v_scores t_score_tab;

  -- per-course figures
  v_enrolled PLS_INTEGER;
  v_graded   PLS_INTEGER;
  v_min      NUMBER;
  v_max      NUMBER;
  v_sum      NUMBER;
  v_avg      NUMBER;
  v_label    VARCHAR2(20);
  v_below    PLS_INTEGER;

  -- report-wide figures
  v_courses_done  PLS_INTEGER := 0;
  v_below_total   PLS_INTEGER := 0;
  v_best_avg      NUMBER;
  v_best_course   courses.course_code%TYPE;
BEGIN
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_min := NULL;    v_max := NULL;  v_avg := NULL;  v_below := 0;
    v_names.DELETE;   v_scores.DELETE;

    -- Pass 1: one cursor FOR loop over this course's enrollments.
    FOR r IN c_enr(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        IF v_min IS NULL OR r.score < v_min THEN v_min := r.score; END IF;
        IF v_max IS NULL OR r.score > v_max THEN v_max := r.score; END IF;
        v_names(v_graded)  := r.full_name;     -- remember for the below-average pass
        v_scores(v_graded) := r.score;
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

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students
                         || ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Min: ' || v_min || ' | Max: ' || v_max
                           || ' | Average: ' || TO_CHAR(v_avg, 'FM990.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('Result: ' || v_label);

    -- Pass 2: students below the course average (scan the collection).
    IF v_graded > 0 THEN
      FOR k IN 1 .. v_graded LOOP
        IF v_scores(k) < v_avg THEN
          v_below := v_below + 1;
          DBMS_OUTPUT.PUT_LINE('  Below average: ' || v_names(k)
                               || ' (' || v_scores(k) || ')');
        END IF;
      END LOOP;
      IF v_below = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  Below average: none');
      END IF;
    END IF;

    -- report-wide bookkeeping
    v_courses_done := v_courses_done + 1;
    v_below_total  := v_below_total + v_below;
    IF v_graded > 0 AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg    := v_avg;
      v_best_course := v_course.course_code;
    END IF;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_done);
  IF v_best_course IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average: ' || v_best_course || ' (' || TO_CHAR(v_best_avg, 'FM990.00') || ')');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average: none (no graded courses)');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_below_total);
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN
      CLOSE c_courses;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
