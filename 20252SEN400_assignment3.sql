
-- ===========================================
-- TASK A1: Students with Average Score >= 85
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

with StudentScores AS (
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
FROM StudentScores
ORDER BY student_rank;


SET SERVEROUTPUT ON;


-- ===========================================
-- TASK A2: Course Demand and Fill Rate
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

DECLARE
    v_course_code courses.course_code%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_fill_rate NUMBER;
    v_demand VARCHAR2(30);
    v_low NUMBER := 0;
    v_moderate NUMBER := 0;
    v_high NUMBER := 0;

BEGIN
    FOR i IN 101..115 LOOP
 SELECT course_code, credits, max_students
INTO v_course_code, v_credits, v_max_students
FROM courses
 WHERE course_id = i;

SELECT COUNT(*)
INTO v_enrolled
 FROM enrollments
 WHERE course_id = i;
IF v_max_students > 0 THEN
     v_fill_rate :=
     ROUND(v_enrolled / v_max_students * 100, 1);
     ELSE
     v_fill_rate := 0;
    END IF;
    CASE
 WHEN v_fill_rate < 20 THEN
 v_demand := 'Low Demand';
 WHEN v_fill_rate < 50 THEN
 v_demand := 'Moderate Demand';
 ELSE
  v_demand := 'High Demand';
 END CASE;
 IF v_demand = 'Low Demand' THEN
 v_low := v_low + 1;
 ELSIF v_demand = 'Moderate Demand' THEN
 v_moderate := v_moderate + 1;
 ELSE
v_high := v_high + 1;
 END IF;

 DBMS_OUTPUT.PUT_LINE(
    'Course: ' || v_course_code ||
    ' | Credits: ' || v_credits ||
    ' | Enrolled: ' || v_enrolled ||
    ' | Fill Rate: ' || v_fill_rate || '%' ||
    ' | ' || v_demand
    );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand Courses: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand Courses: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand Courses: ' || v_high);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error: A course ID from 101 to 115 was not found.'
        );
END;
/


-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

BEGIN
    -- Mark graded enrollments in Mathematics courses as Completed.
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    -- SQL%FOUND and SQL%ROWCOUNT refer to the UPDATE just executed.
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    -- ROLLBACK restores the original statuses; COMMIT would save them permanently.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND - Test 2 (student 1050, course 105)
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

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

-- SQL%ISOPEN is always FALSE for an implicit SQL cursor because Oracle
-- closes it automatically after the DELETE statement finishes.

-- ===========================================
-- TASK B2: SQL%NOTFOUND - Test 1 (missing enrollment)
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================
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
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

DECLARE
    -- Cursor returns students in the September 2024 cohort.
    CURSOR c_students IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC NULLS LAST;

    -- Record holds one fetched row.
    v_student c_students%ROWTYPE;

    v_total     NUMBER := 0;
    v_gpa_count NUMBER := 0;
    v_gpa_sum   NUMBER := 0;

BEGIN
    OPEN c_students;

    LOOP
        FETCH c_students INTO v_student;
        EXIT WHEN c_students%NOTFOUND;

        v_total := v_total + 1;

        IF v_student.gpa IS NOT NULL THEN
            v_gpa_sum := v_gpa_sum + v_student.gpa;
            v_gpa_count := v_gpa_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_total || '. ' || v_student.full_name ||
            ' (' || v_student.student_id || ')' ||
            ' | ' || NVL(v_student.email, 'No email') ||
            ' | GPA ' || NVL(TO_CHAR(v_student.gpa), 'N/A')
        );
    END LOOP;

    CLOSE c_students;

    DBMS_OUTPUT.PUT_LINE('-----------------------------');
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total);

    IF v_gpa_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' ||
            ROUND(v_gpa_sum / v_gpa_count, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average GPA: No GPA available');
    END IF;

EXCEPTION
WHEN OTHERS THEN
IF c_students%ISOPEN THEN
 CLOSE c_students;
 END IF;

DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/



-- ===========================================
-- TASK C2: Cursor Attributes
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

DECLARE
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC NULLS LAST;

    v_employee c_employees%ROWTYPE;

BEGIN
    -- Cursor is closed before OPEN.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed');
    END IF;

    OPEN c_employees;

    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    END IF;

    LOOP
        FETCH c_employees INTO v_employee;
        EXIT WHEN c_employees%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            c_employees%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Salary: ' || v_employee.salary
        );

        EXIT WHEN c_employees%ROWCOUNT >= 5;
    END LOOP;

    -- This is the number fetched by this cursor, not the table's total rows.
    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || c_employees%ROWCOUNT
    );

    CLOSE c_employees;

    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF c_employees%ISOPEN THEN
            CLOSE c_employees;
        END IF;

DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/


-- ===========================================
-- TASK D1: Course Roster
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor parameter allows us to select a different course each time.
    CURSOR c_roster (p_course_id COURSES.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM STUDENTS s
        JOIN ENROLLMENTS e
          ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_total       NUMBER;
    v_graded      NUMBER;
    v_score_sum   NUMBER;
    v_average     NUMBER;
    v_has_students BOOLEAN;

BEGIN
    -- Process the three courses required by the assignment.
    FOR course_rec IN (
        SELECT course_id, course_name
        FROM COURSES
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Course ID: ' || course_rec.course_id);
        DBMS_OUTPUT.PUT_LINE('================================');

        v_total := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_has_students := FALSE;

        -- Cursor FOR loop automatically opens, fetches and closes the cursor.
        FOR student_rec IN c_roster(course_rec.course_id)
        LOOP
            v_has_students := TRUE;
            v_total := v_total + 1;

            IF student_rec.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    student_rec.full_name || ' | Not graded'
                );
            ELSE
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + student_rec.score;

                DBMS_OUTPUT.PUT_LINE(
                    student_rec.full_name || ' | Score: ' ||
                    student_rec.score || ' | Grade: ' ||
                    NVL(student_rec.grade, 'Not assigned')
                );
            END IF;
        END LOOP;

        IF NOT v_has_students THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total);
            DBMS_OUTPUT.PUT_LINE('Students graded: ' || v_graded);

            IF v_graded > 0 THEN
                v_average := v_score_sum / v_graded;

                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    TO_CHAR(ROUND(v_average, 2), 'FM999990.00')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('Average graded score: No graded scores');
            END IF;
        END IF;

        DBMS_OUTPUT.NEW_LINE;
    END LOOP;
END;
/


-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_departments IS
        SELECT department_name
        FROM departments
        ORDER BY department_name;

    CURSOR c_staff (
        p_department VARCHAR2,
        p_min_salary NUMBER
    ) IS
        SELECT first_name || ' ' || last_name AS full_name,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_average_salary NUMBER;
    v_staff_count NUMBER := 0;
    v_department_staff NUMBER;
BEGIN
    FOR d IN c_departments LOOP
        SELECT AVG(salary), COUNT(*)
        INTO v_average_salary, v_department_staff
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || d.department_name
        );

        IF v_department_staff = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Average salary: ' || ROUND(v_average_salary, 2)
            );

            FOR e IN c_staff(
                d.department_name,
                v_average_salary
            ) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    e.full_name ||
                    ' | Salary: ' || e.salary ||
                    ' | Above average by: ' ||
                    ROUND(e.salary - v_average_salary, 2)
                );

                v_staff_count := v_staff_count + 1;
            END LOOP;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_staff_count
    );
END;
/


-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Student: Umwali Denyse | ID: 20252SEN400
-- Change v_report to HONOURS, PROBATION, NEW_INTAKE, and an invalid value
-- and run this block four times to capture all required outputs.
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor variable can be opened for different SELECT queries.
    v_cursor SYS_REFCURSOR;

    v_report VARCHAR2(20) := 'HONOURS';

    -- Variables receive the rows returned by the cursor.
    v_student_id     STUDENTS.student_id%TYPE;
    v_full_name      VARCHAR2(200);
    v_gpa             STUDENTS.gpa%TYPE;
    v_enrollment_date STUDENTS.enrollment_date%TYPE;

    v_row_count NUMBER := 0;

BEGIN
    -- Select the query according to the report type.
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM STUDENTS
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    -- Fetch only when a recognized report opened the cursor.
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        LOOP
            FETCH v_cursor
            INTO v_student_id,
                 v_full_name,
                 v_gpa,
                 v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_row_count := v_row_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name || ' | GPA: ' ||
                NVL(TO_CHAR(v_gpa), 'N/A') ||
                ' | Enrolled: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);

        CLOSE v_cursor;
    END IF;
END;
/


-- ===========================================
-- TASK F1: Score Curve for Introduction to Programming
-- Student: Umwali Denyse | ID: 20252SEN400
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    -- Select graded enrollments in course 101 with scores below 80.
    -- FOR UPDATE locks selected rows against conflicting updates until COMMIT or ROLLBACK.
    CURSOR c_score_curve IS
        SELECT student_id, score, grade
        FROM ENROLLMENTS
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score ENROLLMENTS.score%TYPE;
    v_new_grade ENROLLMENTS.grade%TYPE;
    v_count     NUMBER := 0;

BEGIN
    -- The cursor FOR loop automatically opens, fetches and closes the cursor.
    FOR rec IN c_score_curve
    LOOP
        -- Add 3 points, never exceeding 100.
        v_new_score := LEAST(rec.score + 3, 100);

        -- Recalculate the letter grade using the assignment's scale.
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

        -- Update the exact row currently fetched by the cursor.
        UPDATE ENROLLMENTS
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_score_curve;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            TO_CHAR(rec.score) || ' (' || rec.grade || ') -> ' ||
            TO_CHAR(v_new_score) || ' (' || v_new_grade || ')'
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    -- ROLLBACK restores the original scores and grades.
    -- COMMIT would permanently save the changes instead.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

EXCEPTION
    WHEN OTHERS THEN
        -- Release any open cursor and locks by rolling back.
        IF c_score_curve%ISOPEN THEN
            CLOSE c_score_curve;
        END IF;

        ROLLBACK;
        RAISE;
END;
/


SET SERVEROUTPUT ON;

DECLARE
    -- ===========================================
    -- TASK G1: Computer Science Course Performance Report
    -- Student: Umwali Denyse | ID: 20252SEN400
    -- ===========================================

    -- Explicit outer cursor over Computer Science courses.
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               c.instructor,
               c.max_students
        FROM COURSES c
        JOIN DEPARTMENTS d
          ON c.department_id = d.department_id
        WHERE d.department_name = 'Computer Science'
        ORDER BY c.course_code;

    -- Inner parameterized cursor for each course's enrollments.
    CURSOR c_enrollments (
        p_course_id COURSES.course_id%TYPE
    ) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM ENROLLMENTS e
        JOIN STUDENTS s
          ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY s.first_name, s.last_name;

    -- Outer cursor fetch record.
    v_course c_courses%ROWTYPE;

    -- Course statistics.
    v_enrolled       NUMBER;
    v_graded         NUMBER;
    v_below_average  NUMBER;
    v_score_sum      NUMBER;
    v_min_score      ENROLLMENTS.score%TYPE;
    v_max_score      ENROLLMENTS.score%TYPE;
    v_average        NUMBER;
    v_label          VARCHAR2(30);

    -- Overall summary.
    v_courses_processed NUMBER := 0;
    v_courses_with_scores NUMBER := 0;
    v_highest_average   NUMBER := NULL;
    v_best_course       COURSES.course_name%TYPE := NULL;
    v_total_below       NUMBER := 0;

BEGIN
    -- Explicit OPEN required for the outer cursor.
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        -- Reset statistics for each course.
        v_enrolled := 0;
        v_graded := 0;
        v_below_average := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || NVL(v_course.instructor, 'Not specified')
        );

        -- First pass: calculate statistics inside the cursor loop.
        FOR e_rec IN c_enrollments(v_course.course_id)
        LOOP
            v_enrolled := v_enrolled + 1;

            IF e_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + e_rec.score;

                IF v_min_score IS NULL
                   OR e_rec.score < v_min_score THEN
                    v_min_score := e_rec.score;
                END IF;

                IF v_max_score IS NULL
                   OR e_rec.score > v_max_score THEN
                    v_max_score := e_rec.score;
                END IF;
            END IF;
        END LOOP;

        -- Calculate average only when at least one score exists.
        IF v_graded > 0 THEN
            v_average := v_score_sum / v_graded;

            CASE
                WHEN v_average >= 85 THEN
                    v_label := 'Strong';
                WHEN v_average >= 75 THEN
                    v_label := 'Satisfactory';
                ELSE
                    v_label := 'Needs Attention';
            END CASE;

            -- Update the highest course average for the summary.
            IF v_highest_average IS NULL
               OR v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_best_course := v_course.course_name;
            END IF;

            v_courses_with_scores := v_courses_with_scores + 1;
        ELSE
            v_label := 'No results yet';
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled ||
            ' / ' || v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || ROUND(v_average, 2)
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);

        -- Second pass: identify students below the calculated average.
        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Students below course average:');

            FOR e_rec IN c_enrollments(v_course.course_id)
            LOOP
                IF e_rec.score IS NOT NULL
                   AND e_rec.score < v_average THEN
                    DBMS_OUTPUT.PUT_LINE('  - ' || e_rec.full_name);

                    v_below_average := v_below_average + 1;
                    v_total_below := v_total_below + 1;
                END IF;
            END LOOP;

            IF v_below_average = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  None');
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Students below course average: N/A'
            );
        END IF;

        DBMS_OUTPUT.NEW_LINE;
    END LOOP;

    -- Close the explicit outer cursor.
    CLOSE c_courses;

    -- Final summary.
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('COMPUTER SCIENCE SUMMARY');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );

    IF v_courses_with_scores > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Course with highest average: ' || v_best_course
        );
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' ||
            ROUND(v_highest_average, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Course with highest average: None'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || v_total_below
    );

EXCEPTION
    WHEN OTHERS THEN
        -- Ensure the explicit outer cursor is closed on errors.
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        RAISE;
END;
/




