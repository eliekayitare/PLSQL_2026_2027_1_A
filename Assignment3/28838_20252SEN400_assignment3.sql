
-- =====================================================
-- AUCA - INSY 8311: Database Development with PL/SQL
-- ASSIGNMENT 3: Cursors and Advanced Data Processing
-- TASK A1: Student Performance Ranking
-- Student 1: Iragena Liliane | ID: 28838
-- Student 2: Group Member | ID: 20252SEN400
-- =====================================================

-- This query identifies students whose average graded
-- course score is 85 or above. It counts graded courses,
-- calculates average and highest scores, and ranks
-- students according to their average performance.

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
HAVING AVG(e.score) >= 85
ORDER BY student_rank;

-- =====================================================
-- TASK A2: Course Demand Analysis
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

-- This block uses a numeric FOR loop to process courses
-- from 101 to 115. SELECT INTO retrieves each course's
-- details and enrollment count. CASE classifies demand,
-- while IF statements count courses in each category.

DECLARE
    v_course_code COURSES.COURSE_CODE%TYPE;
    v_credits COURSES.CREDITS%TYPE;
    v_max_students COURSES.MAX_STUDENTS%TYPE;
    v_enrolled_count ENROLLMENTS.STUDENT_ID%TYPE;
    v_fill_rate NUMBER(5,1);
    v_demand_label VARCHAR2(20);

    v_low_count NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count NUMBER := 0;

BEGIN
    FOR i IN 101..115 LOOP

        SELECT
            c.course_code,
            c.credits,
            c.max_students,
            COUNT(e.student_id),
            CASE
                WHEN NVL(c.max_students, 0) = 0 THEN 0
                ELSE ROUND(
                    COUNT(e.student_id) / c.max_students * 100, 1
                )
            END
        INTO
            v_course_code,
            v_credits,
            v_max_students,
            v_enrolled_count,
            v_fill_rate
        FROM courses c
        LEFT JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE c.course_id = i
        GROUP BY
            c.course_code,
            c.credits,
            c.max_students;

        -- Classify each course according to its fill rate.
        v_demand_label :=
            CASE
                WHEN v_fill_rate < 20 THEN 'Low Demand'
                WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                ELSE 'High Demand'
            END;

        -- Count courses in each demand category.
        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled_count ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | Demand: ' || v_demand_label
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== COURSE DEMAND SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);

END;
/

-- =====================================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

-- Update all graded enrollments belonging to courses
-- in the Mathematics department.
-- SQL%FOUND checks whether any rows were updated.
-- SQL%ROWCOUNT returns the number of affected rows.

SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE UPPER(department) = 'MATHEMATICS'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- COMMIT would permanently save these changes.
    -- ROLLBACK restores the original enrollment statuses.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

END;
/

-- =====================================================
-- TASK B2: SQL%NOTFOUND
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

-- This block deletes an enrollment using both student_id
-- and course_id. SQL%NOTFOUND checks whether the DELETE
-- statement affected zero rows.
-- SQL%ISOPEN is always FALSE for an implicit cursor
-- because Oracle automatically opens and closes it.

DECLARE
    v_student_id ENROLLMENTS.STUDENT_ID%TYPE := 1050;
    v_course_id ENROLLMENTS.COURSE_ID%TYPE := 999;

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

    -- COMMIT would permanently delete the enrollment.
    -- ROLLBACK restores the original data.
    ROLLBACK;

END;
/
-- =====================================================
-- TASK C1: EXPLICIT CURSOR
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Explicit cursor for students in the 2024-09-01 cohort
    CURSOR c_students IS
        SELECT *
        FROM students
        WHERE TRUNC(enrollment_date) = DATE '2024-09-01'
        ORDER BY student_id;

    -- Store one complete student record
    v_student students%ROWTYPE;

    -- Store the cohort's average GPA
    v_average_gpa NUMBER(5,2);

BEGIN
    OPEN c_students;

    LOOP
        FETCH c_students INTO v_student;

        EXIT WHEN c_students%NOTFOUND;

        -- Calculate the average GPA of the cohort
        SELECT ROUND(AVG(gpa), 2)
        INTO v_average_gpa
        FROM students
        WHERE TRUNC(enrollment_date) = DATE '2024-09-01';

        DBMS_OUTPUT.PUT_LINE(
            'Student ID: ' || v_student.student_id ||
            ' | Name: ' || v_student.first_name ||
            ' ' || v_student.last_name ||
            ' | GPA: ' || NVL(TO_CHAR(v_student.gpa), 'N/A') ||
            ' | Cohort Average GPA: ' ||
            NVL(TO_CHAR(v_average_gpa), 'N/A')
        );
    END LOOP;

    CLOSE c_students;

    DBMS_OUTPUT.PUT_LINE('Explicit cursor closed successfully.');

EXCEPTION
    WHEN OTHERS THEN
        IF c_students%ISOPEN THEN
            CLOSE c_students;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
-- =====================================================
-- TASK C2: EXPLICIT CURSOR - TOP 5 EMPLOYEES
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_employees IS
        SELECT *
        FROM employees
        ORDER BY salary DESC;

    v_employee employees%ROWTYPE;

BEGIN
    OPEN c_employees;

    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Employee cursor is OPEN.');
    END IF;

    LOOP
        FETCH c_employees INTO v_employee;

        EXIT WHEN c_employees%NOTFOUND;
        EXIT WHEN c_employees%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(
            'Rank: ' || c_employees%ROWCOUNT ||
            ' | Employee ID: ' || v_employee.employee_id ||
            ' | Name: ' || v_employee.first_name ||
            ' ' || v_employee.last_name ||
            ' | Salary: ' || TO_CHAR(v_employee.salary)
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total employees displayed: ' || LEAST(c_employees%ROWCOUNT, 5)
    );

    CLOSE c_employees;

    IF NOT c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Employee cursor is CLOSED.');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF c_employees%ISOPEN THEN
            CLOSE c_employees;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
-- =====================================================
-- TASK D1: PARAMETERIZED CURSOR
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_course_roster (p_course_id COURSES.COURSE_ID%TYPE) IS
        SELECT
            s.student_id,
            s.first_name,
            s.last_name,
            e.grade,
            e.score
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY s.student_id;

BEGIN
    FOR v_course IN (
        SELECT course_id, course_name, course_code
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            '===================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        FOR v_student IN c_course_roster(v_course.course_id)
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Student ID: ' || v_student.student_id ||
                ' | Name: ' || v_student.first_name ||
                ' ' || v_student.last_name ||
                ' | Grade: ' || NVL(v_student.grade, 'N/A') ||
                ' | Score: ' || NVL(TO_CHAR(v_student.score), 'N/A')
            );
        END LOOP;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Course rosters completed.');

END;
/
-- =====================================================
-- TASK D2: NESTED CURSORS
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Outer cursor: get all departments
    CURSOR c_departments IS
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id;

    -- Inner parameterized cursor:
    -- Find employees earning above their department average
    CURSOR c_high_salary (
        p_department_name DEPARTMENTS.DEPARTMENT_NAME%TYPE
    ) IS
        SELECT
            employee_id,
            first_name,
            last_name,
            salary
        FROM employees
        WHERE UPPER(department) = UPPER(p_department_name)
          AND salary > (
              SELECT AVG(salary)
              FROM employees
              WHERE UPPER(department) = UPPER(p_department_name)
          )
        ORDER BY salary DESC;

    v_employee_count NUMBER;

BEGIN
    -- Outer loop: process each department
    FOR v_department IN c_departments
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            '===================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || v_department.department_name
        );

        v_employee_count := 0;

        -- Inner loop: process employees above department average
        FOR v_employee IN c_high_salary(v_department.department_name)
        LOOP
            v_employee_count := v_employee_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                'Employee ID: ' || v_employee.employee_id ||
                ' | Name: ' || v_employee.first_name ||
                ' ' || v_employee.last_name ||
                ' | Salary: ' || v_employee.salary
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Employees above department average: ' ||
            v_employee_count
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Nested cursor report completed.');

END;
/
-- =====================================================
-- TASK E1: SYS_REFCURSOR
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    v_report_cursor SYS_REFCURSOR;

    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_first_name STUDENTS.FIRST_NAME%TYPE;
    v_last_name STUDENTS.LAST_NAME%TYPE;
    v_gpa STUDENTS.GPA%TYPE;
    v_status VARCHAR2(30);

    v_category VARCHAR2(30);

BEGIN
    -- Open a weak REF CURSOR for the student report
    OPEN v_report_cursor FOR
        SELECT student_id, first_name, last_name, gpa, status
        FROM students
        ORDER BY student_id;

    LOOP
        FETCH v_report_cursor
        INTO v_student_id, v_first_name, v_last_name, v_gpa, v_status;

        EXIT WHEN v_report_cursor%NOTFOUND;

        -- Classify students into report categories
        v_category :=
            CASE
                WHEN UPPER(v_status) = 'HONOURS' THEN 'HONOURS'
                WHEN UPPER(v_status) = 'PROBATION' THEN 'PROBATION'
                WHEN UPPER(v_status) = 'NEW_INTAKE' THEN 'NEW_INTAKE'
                ELSE 'UNKNOWN'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'Student ID: ' || v_student_id ||
            ' | Name: ' || v_first_name || ' ' || v_last_name ||
            ' | GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') ||
            ' | Status: ' || NVL(v_status, 'NULL') ||
            ' | Category: ' || v_category
        );
    END LOOP;

    CLOSE v_report_cursor;

    DBMS_OUTPUT.PUT_LINE('SYS_REFCURSOR report completed.');

EXCEPTION
    WHEN OTHERS THEN
        IF v_report_cursor%ISOPEN THEN
            CLOSE v_report_cursor;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
-- =====================================================
-- TASK E1: SYS_REFCURSOR - ONE CURSOR, THREE REPORTS
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    -- SYS_REFCURSOR variable
    v_report_cursor SYS_REFCURSOR;

    -- Change this value for each of the four tests
    v_report VARCHAR2(30) := 'HONOURS';

    -- Variables for fetched records
    v_student_id STUDENTS.STUDENT_ID%TYPE;
    v_full_name VARCHAR2(101);
    v_gpa STUDENTS.GPA%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;

BEGIN
    DBMS_OUTPUT.PUT_LINE('REPORT TYPE: ' || v_report);
    DBMS_OUTPUT.PUT_LINE('====================================');

    -- Open the same cursor variable for different reports
    IF UPPER(v_report) = 'HONOURS' THEN

        OPEN v_report_cursor FOR
            SELECT
                student_id,
                first_name || ' ' || last_name AS full_name,
                gpa,
                enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF UPPER(v_report) = 'PROBATION' THEN

        OPEN v_report_cursor FOR
            SELECT
                student_id,
                first_name || ' ' || last_name AS full_name,
                gpa,
                enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF UPPER(v_report) = 'NEW_INTAKE' THEN

        OPEN v_report_cursor FOR
            SELECT
                student_id,
                first_name || ' ' || last_name AS full_name,
                gpa,
                enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    -- Fetch records only when a valid report was opened
    IF UPPER(v_report) IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN

        LOOP
            FETCH v_report_cursor
            INTO v_student_id,
                 v_full_name,
                 v_gpa,
                 v_enrollment_date;

            EXIT WHEN v_report_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Student ID: ' || v_student_id ||
                ' | Name: ' || v_full_name ||
                ' | GPA: ' || v_gpa ||
                ' | Enrollment Date: ' ||
                TO_CHAR(v_enrollment_date, 'DD-MON-YYYY')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total students: ' ||
                             v_report_cursor%ROWCOUNT);

        CLOSE v_report_cursor;

        DBMS_OUTPUT.PUT_LINE('Report cursor closed.');

    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF v_report_cursor%ISOPEN THEN
            CLOSE v_report_cursor;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
-- =====================================================
-- TASK F1: FOR UPDATE AND WHERE CURRENT OF
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_scores IS
        SELECT enrollment_id, student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score NUMBER(5,2);
    v_new_grade VARCHAR2(2);
    v_count NUMBER := 0;

BEGIN
    FOR v_record IN c_scores
    LOOP
        v_new_score := LEAST(v_record.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_scores;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || v_record.student_id ||
            ': ' || v_record.score || ' (' || v_record.grade ||
            ') -> ' || v_new_score || ' (' || v_new_grade || ')'
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    -- FOR UPDATE locks selected rows against conflicting updates.
    -- Locks are released when COMMIT or ROLLBACK occurs.
    -- COMMIT would permanently save the score changes.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');

END;
/

-- =====================================================
-- TASK G1: NESTED CURSORS - COMPUTER SCIENCE REPORT
-- Student: Iragena Liliane | ID: 28838
-- Group Member ID: 20252SEN400
-- =====================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Outer explicit cursor: Computer Science courses
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, max_students
        FROM courses
        WHERE UPPER(department) = 'COMPUTER SCIENCE'
        ORDER BY course_code;

    -- Inner parameterized cursor: enrollments for one course
    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT s.student_id, s.first_name, s.last_name,
               e.score
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_below_count NUMBER;
    v_total_below NUMBER := 0;
    v_courses_processed NUMBER := 0;

    v_highest_average NUMBER := -1;
    v_highest_course VARCHAR2(100);

    v_demand_label VARCHAR2(30);

BEGIN
    DBMS_OUTPUT.PUT_LINE('COMPUTER SCIENCE DEPARTMENT REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_below_count := 0;

        -- First inner cursor loop: calculate statistics
        FOR v_student IN c_enrollments(v_course.course_id)
        LOOP
            v_enrolled := v_enrolled + 1;

            IF v_student.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + v_student.score;

                IF v_min_score IS NULL
                   OR v_student.score < v_min_score THEN
                    v_min_score := v_student.score;
                END IF;

                IF v_max_score IS NULL
                   OR v_student.score > v_max_score THEN
                    v_max_score := v_student.score;
                END IF;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Course: ' ||
                             v_course.course_code || ' - ' ||
                             v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled ||
                             ' / ' || v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);

        IF v_graded > 0 THEN
            v_average := v_score_sum / v_graded;

            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE('Average score: ' ||
                                 ROUND(v_average, 2));

            -- CASE classification based on average score
            v_demand_label :=
                CASE
                    WHEN v_average >= 85 THEN 'Strong'
                    WHEN v_average >= 75 THEN 'Satisfactory'
                    ELSE 'Needs Attention'
                END;

            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_demand_label);

            IF v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_highest_course := v_course.course_code;
            END IF;

            -- Second inner cursor loop: list below-average students
            DBMS_OUTPUT.PUT_LINE('Students below course average:');

            FOR v_student IN c_enrollments(v_course.course_id)
            LOOP
                IF v_student.score IS NOT NULL
                   AND v_student.score < v_average THEN

                    DBMS_OUTPUT.PUT_LINE(
                        v_student.first_name || ' ' ||
                        v_student.last_name || ' - ' ||
                        v_student.score
                    );

                    v_below_count := v_below_count + 1;
                    v_total_below := v_total_below + 1;
                END IF;
            END LOOP;

            IF v_below_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('None');
            END IF;

            DBMS_OUTPUT.PUT_LINE('Below-average students: ' ||
                                 v_below_count);

        ELSE
            v_average := NULL;
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
            DBMS_OUTPUT.PUT_LINE('Performance: No results yet');
            DBMS_OUTPUT.PUT_LINE('Students below course average: None');
        END IF;
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT SUMMARY');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);

    IF v_highest_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE('Course with highest average: ' ||
                             v_highest_course);
        DBMS_OUTPUT.PUT_LINE('Highest average: ' ||
                             ROUND(v_highest_average, 2));
    ELSE
        DBMS_OUTPUT.PUT_LINE('No graded course results available.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total below-average students: ' ||
                         v_total_below);

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
