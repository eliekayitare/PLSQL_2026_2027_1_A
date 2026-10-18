-- ===========================================
-- TASK A1: Student Performance Ranking
-- ===========================================
-- This query calculates each student's number of graded courses,
-- average score, and highest score. It ranks students by average
-- score, displaying only students whose average is 85 or above.

WITH student_performance AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS full_name,
        COUNT(e.score) AS graded_courses,
        ROUND(AVG(e.score), 1) AS average_score,
        MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name
    HAVING AVG(e.score) >= 85
)
SELECT
    student_id,
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM student_performance
ORDER BY student_rank;


-- ===========================================
-- TASK A2: Course Enrollment and Demand Analysis
-- ===========================================
-- This block loops through course IDs 101 to 115.
-- SELECT INTO retrieves course information and the enrollment count.
-- CASE classifies courses by fill rate, while IF statements
-- count the courses in each demand category.

SET SERVEROUTPUT ON;

DECLARE
    -- Variables use %TYPE to match the table column data types.
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;

    v_enrolled      NUMBER;
    v_fill_rate     NUMBER;
    v_demand        VARCHAR2(30);

    -- Counters for the three demand categories.
    v_low           NUMBER := 0;
    v_moderate      NUMBER := 0;
    v_high          NUMBER := 0;

BEGIN
    -- Process course IDs from 101 through 115.
    FOR i IN 101..115 LOOP

        -- Retrieve the course details.
        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM courses
        WHERE course_id = i;

        -- Count the students enrolled in the current course.
        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = i;

        -- Calculate the fill rate as a percentage.
        IF v_max_students > 0 THEN
            v_fill_rate := ROUND(
                (v_enrolled / v_max_students) * 100, 1
            );
        ELSE
            v_fill_rate := 0;
        END IF;

        -- Classify the course according to its fill rate.
        v_demand := CASE
            WHEN v_fill_rate < 20 THEN 'Low Demand'
            WHEN v_fill_rate < 50 THEN 'Moderate Demand'
            ELSE 'High Demand'
        END;

        -- Count courses in each demand category.
        IF v_demand = 'Low Demand' THEN
            v_low := v_low + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_moderate := v_moderate + 1;
        ELSE
            v_high := v_high + 1;
        END IF;

        -- Display the information for the current course.
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | Demand: ' || v_demand
        );

    END LOOP;

    -- Display the final totals for each category.
    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand Courses: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand Courses: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand Courses: ' || v_high);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error: A course ID between 101 and 115 was not found.'
        );

    WHEN TOO_MANY_ROWS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error: A course ID returned multiple records.'
        );
END;
/

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- ===========================================
-- Update graded enrollments belonging to Mathematics courses.
-- SQL%FOUND checks whether any rows were updated.
-- SQL%ROWCOUNT returns the number of updated rows.
-- ROLLBACK undoes the update after testing.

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

    -- Immediately check the implicit cursor attributes.
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- Undo the update to preserve the original data.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Test 1: Student 1050, Course 999
-- ===========================================
-- Delete an enrollment matching both IDs.
-- SQL%NOTFOUND checks whether the DELETE affected zero rows.
-- ROLLBACK undoes any deletion after testing.
-- SQL%ISOPEN is always FALSE after an implicit SQL statement
-- because Oracle automatically manages and closes implicit cursors.

SET SERVEROUTPUT ON;

DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Test 2: Student 1050, Course 105
-- ===========================================
-- Delete an enrollment matching both IDs.
-- SQL%NOTFOUND checks whether the DELETE affected zero rows.
-- ROLLBACK undoes any deletion after testing.
-- SQL%ISOPEN is always FALSE after an implicit SQL statement
-- because Oracle automatically manages and closes implicit cursors.

DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN, FETCH, CLOSE
-- ===========================================
-- This explicit cursor retrieves students enrolled on
-- 2024-09-01 and orders them by GPA from highest to lowest.
-- The cursor's %ROWTYPE defines a record for each fetched row.
-- The total and average GPA are calculated inside the loop.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare an explicit cursor for the required cohort.
    CURSOR student_cursor IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    -- Declare a record with the same structure as the cursor result.
    v_student student_cursor%ROWTYPE;

    v_total_students NUMBER := 0;
    v_total_gpa      NUMBER := 0;
    v_average_gpa    NUMBER;

BEGIN
    -- Open the cursor to execute its query.
    OPEN student_cursor;

    LOOP
        -- Fetch the next student's information.
        FETCH student_cursor INTO v_student;

        -- Stop when there are no more rows.
        EXIT WHEN student_cursor%NOTFOUND;

        -- Calculate the total number of students and their GPA.
        v_total_students := v_total_students + 1;
        v_total_gpa := v_total_gpa + NVL(v_student.gpa, 0);

        -- Print the numbered student information.
        DBMS_OUTPUT.PUT_LINE(
            v_total_students || '. ' ||
            v_student.full_name || ' (' ||
            v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            NVL(TO_CHAR(v_student.gpa, 'FM990.0'), 'N/A')
        );
    END LOOP;

    -- Calculate the average GPA inside the block.
    IF v_total_students > 0 THEN
        v_average_gpa := v_total_gpa / v_total_students;

        DBMS_OUTPUT.PUT_LINE('------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total_students);
        DBMS_OUTPUT.PUT_LINE(
            'Cohort average GPA: ' ||
            TO_CHAR(v_average_gpa, 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No students found in this cohort.');
    END IF;

    -- Close the cursor after processing all rows.
    CLOSE student_cursor;

EXCEPTION
    WHEN OTHERS THEN
        -- Close the cursor if an error occurs while it is open.
        IF student_cursor%ISOPEN THEN
            CLOSE student_cursor;
        END IF;

        RAISE;
END;
/

-- ===========================================
-- TASK C2: Explicit Cursor Attributes
-- ===========================================
-- This cursor retrieves employees in descending salary order.
-- %ISOPEN displays the cursor state before opening, after opening,
-- and after closing it.
-- %ROWCOUNT numbers fetched rows and stops the loop after five.
-- After the loop, %ROWCOUNT is five because only five rows
-- have been fetched, not because the table contains five employees.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare a cursor ordered by highest salary first.
    CURSOR employee_cursor IS
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        ORDER BY salary DESC;

    -- Declare a record matching the cursor's result.
    v_employee employee_cursor%ROWTYPE;

BEGIN
    -- Check cursor state before opening.
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Before OPEN: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Before OPEN: Cursor is closed');
    END IF;

    -- Open the cursor.
    OPEN employee_cursor;

    -- Check cursor state after opening.
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After OPEN: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After OPEN: Cursor is closed');
    END IF;

    LOOP
        -- Fetch the next employee.
        FETCH employee_cursor INTO v_employee;

        -- Stop if there are no more rows.
        EXIT WHEN employee_cursor%NOTFOUND;

        -- Print the employee number using %ROWCOUNT.
        DBMS_OUTPUT.PUT_LINE(
            employee_cursor%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Employee ID: ' || v_employee.employee_id ||
            ' | Salary: ' || v_employee.salary
        );

        -- Stop after printing the top five earners.
        EXIT WHEN employee_cursor%ROWCOUNT >= 5;
    END LOOP;

    -- Display the number of rows fetched.
    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || employee_cursor%ROWCOUNT
    );

    -- Close the cursor.
    CLOSE employee_cursor;

    -- Check cursor state after closing.
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('After CLOSE: Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('After CLOSE: Cursor is closed');
    END IF;

END;
/

-- ===========================================
-- TASK D1: Course Roster
-- ===========================================
-- This parameterized cursor retrieves the students enrolled
-- in a specified course, ordered by score from highest to lowest.
-- Ungraded students appear last.
-- A cursor FOR loop processes the selected courses and their rosters.

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor parameter: identifies the course whose roster is needed.
    CURSOR roster_cursor (
        p_course_id enrollments.course_id%TYPE
    ) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s
          ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_total_students NUMBER;
    v_graded_students NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    -- Process courses 101, 103, and 110.
    FOR course_rec IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || course_rec.course_name ||
            ' (ID: ' || course_rec.course_id || ')'
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------');

        -- Initialize the counters for the current course.
        v_total_students := 0;
        v_graded_students := 0;
        v_total_score := 0;

        -- Retrieve and print the roster using the parameterized cursor.
        FOR student_rec IN roster_cursor(course_rec.course_id) LOOP

            v_total_students := v_total_students + 1;

            IF student_rec.score IS NOT NULL THEN
                v_graded_students := v_graded_students + 1;
                v_total_score := v_total_score + student_rec.score;

                DBMS_OUTPUT.PUT_LINE(
                    student_rec.full_name ||
                    ' | Score: ' || student_rec.score ||
                    ' | Grade: ' || NVL(student_rec.grade, 'N/A')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    student_rec.full_name ||
                    ' | Score: Not graded' ||
                    ' | Grade: ' || NVL(student_rec.grade, 'N/A')
                );
            END IF;

        END LOOP;

        -- Print the course summary.
        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Total students: ' || v_total_students
            );
            DBMS_OUTPUT.PUT_LINE(
                'Number graded: ' || v_graded_students
            );

            -- Calculate the average using graded students only.
            IF v_graded_students > 0 THEN
                v_average_score :=
                    v_total_score / v_graded_students;

                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    ROUND(v_average_score, 2)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: No graded scores'
                );
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE(' ');

    END LOOP;

END;
/

-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- ===========================================
-- The outer cursor FOR loop processes every department.
-- The average salary is calculated for each department.
-- The parameterized cursor retrieves employees whose salary
-- is greater than the department's average salary.
-- The final counter records all employees printed.

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor with two parameters: department name and minimum salary.
    CURSOR staff_cursor (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary employees.salary%TYPE;
    v_department_staff NUMBER;
    v_total_listed NUMBER := 0;

BEGIN
    -- Process every department.
    FOR dept_rec IN (
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || dept_rec.department_name
        );

        -- Calculate the department's average salary and staff count.
        SELECT AVG(salary), COUNT(*)
        INTO v_avg_salary, v_department_staff
        FROM employees
        WHERE department = dept_rec.department_name;

        -- Handle departments without employees.
        IF v_department_staff = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');

        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Average salary: ' || ROUND(v_avg_salary, 2)
            );

            DBMS_OUTPUT.PUT_LINE('Employees earning above average:');

            -- Display employees earning more than the average.
            FOR emp_rec IN staff_cursor(
                dept_rec.department_name,
                v_avg_salary
            ) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    emp_rec.first_name || ' ' ||
                    emp_rec.last_name ||
                    ' | Salary: ' || emp_rec.salary ||
                    ' | Above average by: ' ||
                    ROUND(emp_rec.salary - v_avg_salary, 2)
                );

                v_total_listed := v_total_listed + 1;

            END LOOP;
        END IF;

        DBMS_OUTPUT.PUT_LINE(' ');

    END LOOP;

    -- Print the total number of employees listed.
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_total_listed
    );

END;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR - One Cursor, Three Reports
-- ===========================================
-- SYS_REFCURSOR allows one cursor variable to process
-- different queries that return the same columns.
-- v_report determines which query is opened.
-- Testing Note:
-- This block was executed four times to test all required cases.
-- For each run, we changed the initial value of v_report:
-- 1. 'HONOURS' selects students with GPA >= 3.7, highest GPA first.
-- 2. 'PROBATION' selects students with GPA < 3.0, lowest GPA first.
-- 3. 'NEW_INTAKE' selects students enrolled on or after 2024-09-01,
--    with the most recent enrollment date first.
-- 4. 'INVALID' tests an unrecognized report type and prints
--    'Unknown report type' without opening the cursor.
--
-- We used one SYS_REFCURSOR variable and one common FETCH loop
-- for all three valid reports because their queries return the
-- same four columns in the same order.
-- After fetching the rows, we displayed %ROWCOUNT and closed
-- the cursor. Each test was run separately by changing v_report.

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor variable that can refer to different queries.
    v_cursor SYS_REFCURSOR;

    -- Change this value to test the four required cases.
    v_report VARCHAR2(20) := 'INVALID';

    -- Variables receive the values fetched from the cursor.
    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(101);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;

BEGIN
    -- Open a different query depending on the report type.
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    -- Use one common loop for all valid reports.
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN

        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        LOOP
            FETCH v_cursor
            INTO v_student_id,
                 v_full_name,
                 v_gpa,
                 v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name ||
                ' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
                ' | Enrollment Date: ' ||
                NVL(TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'), 'N/A')
            );
        END LOOP;

        -- Display the number of rows fetched.
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Total rows: ' || v_cursor%ROWCOUNT
        );

        -- Close the cursor after processing the results.
        CLOSE v_cursor;

    END IF;

END;
/

-- =========================================================
-- TASK F1: Score Curve Using FOR UPDATE and WHERE CURRENT OF
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor selects graded enrollments in course 101
    -- with scores below 80 and locks the selected rows.
    CURSOR curve_cursor IS
        SELECT enrollment_id, student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_old_score enrollments.score%TYPE;
    v_new_score enrollments.score%TYPE;
    v_old_grade enrollments.grade%TYPE;
    v_new_grade enrollments.grade%TYPE;

    v_curved_count NUMBER := 0;

BEGIN
    -- Process each selected enrollment.
    FOR rec IN curve_cursor LOOP

        v_old_score := rec.score;
        v_old_grade := rec.grade;

        -- Add 3 points, but never allow a score above 100.
        v_new_score := LEAST(v_old_score + 3, 100);

        -- Recalculate the letter grade using Assignment 2's scale.
        CASE
            WHEN v_new_score >= 90 THEN
                v_new_grade := 'A';
            WHEN v_new_score >= 80 THEN
                v_new_grade := 'B';
            WHEN v_new_score >= 70 THEN
                v_new_grade := 'C';
            WHEN v_new_score >= 60 THEN
                v_new_grade := 'D';
            ELSE
                v_new_grade := 'F';
        END CASE;

        -- Update the current row fetched by the cursor.
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF curve_cursor;

        v_curved_count := v_curved_count + 1;

        -- Display the old and new scores and grades.
        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            TO_CHAR(v_old_score, 'FM990.00') || ' (' ||
            NVL(v_old_grade, 'N/A') || ') -> ' ||
            TO_CHAR(v_new_score, 'FM990.00') || ' (' ||
            NVL(v_new_grade, 'N/A') || ')'
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);

    -- Roll back all score and grade changes as required.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');

    /*
      FOR UPDATE locks the selected rows so other transactions
      cannot modify those rows while this transaction holds the locks.
      The locks are released when the transaction commits or rolls back.
      WHERE CURRENT OF updates the row currently fetched by the cursor.
    */

END;
/

-- =========================================================
-- TASK G1: Computer Science Course Performance Report
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Outer explicit cursor: Computer Science courses in course_code order.
    CURSOR cs_course_cursor IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    -- Inner parameterized cursor: enrollments for one course.
    CURSOR enrollment_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.student_id,
               s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_course cs_course_cursor%ROWTYPE;
    v_enrollment_count NUMBER;
    v_graded_count NUMBER;
    v_score_total NUMBER;
    v_min_score enrollments.score%TYPE;
    v_max_score enrollments.score%TYPE;
    v_average_score NUMBER;
    v_course_label VARCHAR2(30);

    v_course_count NUMBER := 0;
    v_below_average_total NUMBER := 0;
    v_best_course_code courses.course_code%TYPE;
    v_best_course_name courses.course_name%TYPE;
    v_best_average NUMBER := -1;

    v_below_average_count NUMBER;
BEGIN
    OPEN cs_course_cursor;

    LOOP
        FETCH cs_course_cursor INTO v_course;
        EXIT WHEN cs_course_cursor%NOTFOUND;

        v_course_count := v_course_count + 1;
        v_enrollment_count := 0;
        v_graded_count := 0;
        v_score_total := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_below_average_count := 0;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code || ' - ' ||
            v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || NVL(v_course.instructor, 'Not assigned'));

        -- Process every enrollment for this course.
        FOR rec IN enrollment_cursor(v_course.course_id) LOOP
            v_enrollment_count := v_enrollment_count + 1;

            IF rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_total := v_score_total + rec.score;

                IF v_min_score IS NULL OR rec.score < v_min_score THEN
                    v_min_score := rec.score;
                END IF;

                IF v_max_score IS NULL OR rec.score > v_max_score THEN
                    v_max_score := rec.score;
                END IF;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Enrolled students: ' || v_enrollment_count ||
            ' / ' || v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_count);

        IF v_graded_count > 0 THEN
            v_average_score := v_score_total / v_graded_count;

            CASE
                WHEN v_average_score >= 85 THEN
                    v_course_label := 'Strong';
                WHEN v_average_score >= 75 THEN
                    v_course_label := 'Satisfactory';
                ELSE
                    v_course_label := 'Needs Attention';
            END CASE;

            DBMS_OUTPUT.PUT_LINE(
                'Minimum score: ' || TO_CHAR(v_min_score, 'FM990.00')
            );
            DBMS_OUTPUT.PUT_LINE(
                'Maximum score: ' || TO_CHAR(v_max_score, 'FM990.00')
            );
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || TO_CHAR(v_average_score, 'FM990.00')
            );
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_course_label);

            -- Find students below the course average.
            FOR rec IN enrollment_cursor(v_course.course_id) LOOP
                IF rec.score IS NOT NULL
                   AND rec.score < v_average_score THEN

                    DBMS_OUTPUT.PUT_LINE(
                        'Below average: ' || rec.full_name ||
                        ' (Score: ' || TO_CHAR(rec.score, 'FM990.00') || ')'
                    );

                    v_below_average_count := v_below_average_count + 1;
                    v_below_average_total := v_below_average_total + 1;
                END IF;
            END LOOP;

            -- Track the course with the highest average score.
            IF v_average_score > v_best_average THEN
                v_best_average := v_average_score;
                v_best_course_code := v_course.course_code;
                v_best_course_name := v_course.course_name;
            END IF;

        ELSE
            v_course_label := 'No results yet';

            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_course_label);
            DBMS_OUTPUT.PUT_LINE('Below-average students: None');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Total students below average: ' || v_below_average_count
        );
    END LOOP;

    CLOSE cs_course_cursor;

    -- Final report summary.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '================ FINAL SUMMARY ================');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);

    IF v_best_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average course: ' || v_best_course_code ||
            ' - ' || v_best_course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' ||
            TO_CHAR(v_best_average, 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No graded courses found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || v_below_average_total
    );

EXCEPTION
    WHEN OTHERS THEN
        IF cs_course_cursor%ISOPEN THEN
            CLOSE cs_course_cursor;
        END IF;

        RAISE;
END;
/
