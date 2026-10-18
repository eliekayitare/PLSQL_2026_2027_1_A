-- A1 SQL Query 
 WITH student_results AS (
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
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM student_results
ORDER BY student_rank;

--A2 PL/SQL Fundamentals
SET SERVEROUTPUT ON;

DECLARE
    v_course_id    courses.course_id%TYPE;
    v_course_code  courses.course_code%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;

    v_enrolled     NUMBER;
    v_fill_rate    NUMBER;
    v_demand       VARCHAR2(20);

    v_low          NUMBER := 0;
    v_moderate     NUMBER := 0;
    v_high         NUMBER := 0;

BEGIN
    FOR i IN 101..115 LOOP
        BEGIN
            v_course_id := i;

            SELECT
                c.course_code,
                c.credits,
                c.max_students,
                (SELECT COUNT(*)
                 FROM enrollments e
                 WHERE e.course_id = c.course_id)
            INTO
                v_course_code,
                v_credits,
                v_max_students,
                v_enrolled
            FROM courses c
            WHERE c.course_id = v_course_id;

            v_fill_rate :=
                ROUND((v_enrolled / v_max_students) * 100, 1);

            CASE
                WHEN v_fill_rate < 20 THEN
                    v_demand := 'Low Demand';
                WHEN v_fill_rate < 50 THEN
                    v_demand := 'Moderate Demand';
                ELSE
                    v_demand := 'High Demand';
            END CASE;

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course_code ||
                ' | Credits: ' || v_credits ||
                ' | Enrolled: ' || v_enrolled ||
                ' | Fill Rate: ' ||
                TO_CHAR(v_fill_rate, 'FM990.0') ||
                '% | ' || v_demand
            );

            IF v_demand = 'Low Demand' THEN
                v_low := v_low + 1;
            END IF;

            IF v_demand = 'Moderate Demand' THEN
                v_moderate := v_moderate + 1;
            END IF;

            IF v_demand = 'High Demand' THEN
                v_high := v_high + 1;
            END IF;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Course ID ' || i || ' not found.'
                );
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('---------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand Courses: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand Courses: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand Courses: ' || v_high);

END;
/
-- Section B
-- B1 %rowcount and %found 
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
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT ||
            ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
-- B2 %notfound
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
-- Section C 
--C1 OPEN, FETCH, CLOSE with %ROWTYPE
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_students IS
        SELECT
            student_id,
            first_name || ' ' || last_name AS full_name,
            email,
            gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student c_students%ROWTYPE;

    v_count   NUMBER := 0;
    v_total_gpa NUMBER := 0;
    v_average_gpa NUMBER;

BEGIN
    OPEN c_students;

    LOOP
        FETCH c_students INTO v_student;

        EXIT WHEN c_students%NOTFOUND;

        v_count := v_count + 1;
        v_total_gpa := v_total_gpa + v_student.gpa;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' ||
            v_student.full_name || ' (' ||
            v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            TO_CHAR(v_student.gpa, 'FM990.0')
        );
    END LOOP;

    CLOSE c_students;

    IF v_count > 0 THEN
        v_average_gpa := v_total_gpa / v_count;

        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' ||
            TO_CHAR(v_average_gpa, 'FM990.0')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total students: 0');
        DBMS_OUTPUT.PUT_LINE('No students found in this cohort.');
    END IF;
END;
/
--C2 Cursor Attributes
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_employees IS
        SELECT
            employee_id,
            first_name,
            last_name,
            salary
        FROM employees
        ORDER BY salary DESC;

    v_employee c_employees%ROWTYPE;

BEGIN
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open before OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed before OPEN');
    END IF;

    OPEN c_employees;

    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed after OPEN');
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

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || c_employees%ROWCOUNT
    );

    -- %ROWCOUNT counts rows fetched by this cursor,
    -- not all employees in the EMPLOYEES table.
    -- The loop stops after fetching five employees.

    CLOSE c_employees;

    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after CLOSE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed after CLOSE');
    END IF;

END;
/
-- Section D
--D1 Course Roster
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
        SELECT
            c.course_name,
            s.first_name || ' ' || s.last_name AS full_name,
            s.student_id,
            e.score,
            e.grade
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        JOIN students s
            ON e.student_id = s.student_id
        WHERE c.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_course_name courses.course_name%TYPE;
    v_count       NUMBER;
    v_graded      NUMBER;
    v_total_score NUMBER;
    v_average     NUMBER;
    v_found       BOOLEAN;

BEGIN
    FOR course_rec IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || course_rec.course_name
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------');

        v_count := 0;
        v_graded := 0;
        v_total_score := 0;
        v_found := FALSE;

        FOR student_rec IN c_roster(course_rec.course_id) LOOP
            v_found := TRUE;
            v_count := v_count + 1;

            IF student_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score :=
                    v_total_score + student_rec.score;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                student_rec.full_name ||
                ' (' || student_rec.student_id || ')' ||
                ' | Score: ' ||
                CASE
                    WHEN student_rec.score IS NULL
                    THEN 'Not graded'
                    ELSE TO_CHAR(student_rec.score)
                END ||
                ' | Grade: ' ||
                NVL(student_rec.grade, 'Not graded')
            );
        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
            DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

            IF v_graded > 0 THEN
                v_average := v_total_score / v_graded;

                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    TO_CHAR(ROUND(v_average, 1), 'FM990.0')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: No graded scores'
                );
            END IF;
        END IF;

    END LOOP;
END;
/
--D2 Staff Above Their Department Average
SET SERVEROUTPUT ON;
DECLARE
    CURSOR c_departments IS
        SELECT department_id, department_name
        FROM departments
        ORDER BY department_id;

    CURSOR c_staff (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT
            employee_id,
            first_name,
            last_name,
            salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary employees.salary%TYPE;
    v_staff_count NUMBER;
    v_total_listed NUMBER := 0;

BEGIN
    FOR dept_rec IN c_departments LOOP

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || dept_rec.department_name
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------');

        SELECT COUNT(*)
        INTO v_staff_count
        FROM employees
        WHERE department = dept_rec.department_name;

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');

        ELSE
            SELECT AVG(salary)
            INTO v_avg_salary
            FROM employees
            WHERE department = dept_rec.department_name;

            FOR emp_rec IN c_staff(
                dept_rec.department_id,
                v_avg_salary
            ) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    emp_rec.first_name || ' ' ||
                    emp_rec.last_name ||
                    ' | Salary: ' || emp_rec.salary ||
                    ' | Above average by: ' ||
                    TO_CHAR(
                        ROUND(emp_rec.salary - v_avg_salary, 2),
                        'FM999999990.00'
                    )
                );

                v_total_listed := v_total_listed + 1;

            END LOOP;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_total_listed
    );

END;
/
-- Section E 
--E1 One Cursor, Three Reports
SET SERVEROUTPUT ON;
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id     students.student_id%TYPE;
    v_full_name      VARCHAR2(200);
    v_gpa            students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;

    v_count NUMBER := 0;

BEGIN
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT
                student_id,
                first_name || ' ' || last_name AS full_name,
                gpa,
                enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT
                student_id,
                first_name || ' ' || last_name AS full_name,
                gpa,
                enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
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

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN

        LOOP
            FETCH v_cursor INTO
                v_student_id,
                v_full_name,
                v_gpa,
                v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_count := v_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_count || '. ' ||
                v_student_id || ' | ' ||
                v_full_name || ' | GPA: ' ||
                NVL(TO_CHAR(v_gpa, 'FM990.00'), 'NULL') ||
                ' | Enrollment Date: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Total rows: ' || v_cursor%ROWCOUNT
        );

        CLOSE v_cursor;

    END IF;

END;
/
--Section F 
--F1 Score Curve
SET SERVEROUTPUT ON;
DECLARE
    CURSOR c_curve IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count     NUMBER := 0;

BEGIN
    FOR rec IN c_curve LOOP

        v_new_score := LEAST(rec.score + 3, 100);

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

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_curve;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            TO_CHAR(rec.score, 'FM990.0') ||
            ' (' || rec.grade || ') -> ' ||
            TO_CHAR(v_new_score, 'FM990.0') ||
            ' (' || v_new_grade || ')'
        );

        v_count := v_count + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

    -- FOR UPDATE locks the selected rows so other sessions
    -- cannot modify them while this transaction holds the locks.
    -- The row locks are released when COMMIT or ROLLBACK occurs,
    -- not merely when the cursor is closed.

END;
/
-- Section G 
-- G1 Computer Science Course Performance Report
SET SERVEROUTPUT ON;
DECLARE
    -- Explicit outer cursor
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    -- Parameterized inner cursor
    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM enrollments e
        JOIN students s
          ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    -- Store graded students for comparison after calculating average
    TYPE name_array IS TABLE OF VARCHAR2(200)
        INDEX BY PLS_INTEGER;
    TYPE score_array IS TABLE OF NUMBER
        INDEX BY PLS_INTEGER;

    v_names name_array;
    v_scores score_array;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_label VARCHAR2(30);

    v_courses_processed NUMBER := 0;
    v_below_average_total NUMBER := 0;

    v_best_average NUMBER := NULL;
    v_best_course VARCHAR2(200) := NULL;

BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        v_enrolled := 0;
        v_graded := 0;
        v_total_score := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;

        v_names.DELETE;
        v_scores.DELETE;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || NVL(v_course.instructor, 'Not assigned')
        );

        -- Process each enrollment for this course
        FOR enr IN c_enrollments(v_course.course_id) LOOP

            v_enrolled := v_enrolled + 1;

            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + enr.score;

                v_names(v_graded) := enr.full_name;
                v_scores(v_graded) := enr.score;

                IF v_min_score IS NULL
                   OR enr.score < v_min_score THEN
                    v_min_score := enr.score;
                END IF;

                IF v_max_score IS NULL
                   OR enr.score > v_max_score THEN
                    v_max_score := enr.score;
                END IF;
            END IF;

        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled ||
            ' / ' || v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        -- Calculate course statistics and performance label
        IF v_graded > 0 THEN
            v_average := v_total_score / v_graded;
        END IF;

        v_label :=
            CASE
                WHEN v_graded = 0 THEN 'No results yet'
                WHEN v_average >= 85 THEN 'Strong'
                WHEN v_average >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'Minimum score: ' || v_min_score
            );
            DBMS_OUTPUT.PUT_LINE(
                'Maximum score: ' || v_max_score
            );
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' ||
                TO_CHAR(ROUND(v_average, 1), 'FM990.0')
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);

        -- Track the course with the highest average
        IF v_graded > 0 THEN
            IF v_best_average IS NULL
               OR v_average > v_best_average THEN
                v_best_average := v_average;
                v_best_course :=
                    v_course.course_code || ' - ' ||
                    v_course.course_name;
            END IF;
        END IF;

        -- Compare graded students against the course average
        DBMS_OUTPUT.PUT_LINE('Students below course average:');

        DECLARE
            v_below_in_course NUMBER := 0;
        BEGIN
            IF v_graded > 0 THEN
                FOR j IN 1..v_graded LOOP
                    IF v_scores(j) < v_average THEN
                        DBMS_OUTPUT.PUT_LINE(
                            '- ' || v_names(j) ||
                            ' (Score: ' || v_scores(j) || ')'
                        );

                        v_below_in_course := v_below_in_course + 1;
                        v_below_average_total :=
                            v_below_average_total + 1;
                    END IF;
                END LOOP;
            END IF;

            IF v_below_in_course = 0 THEN
                DBMS_OUTPUT.PUT_LINE('None');
            END IF;
        END;

    END LOOP;

    CLOSE c_courses;

    -- Final summary
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== SUMMARY ==========');
    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );

    IF v_best_course IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Course with highest average: ' || v_best_course ||
            ' (Average: ' ||
            TO_CHAR(ROUND(v_best_average, 1), 'FM990.0') || ')'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Course with highest average: No graded results'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total students below course average: ' ||
        v_below_average_total
    );

END;
/
