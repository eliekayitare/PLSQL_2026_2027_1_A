-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has
--           at least p_min_graded graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER (GPAs that changed)
--           p_unchanged  OUT NUMBER (GPAs that stayed the same)
-- Rules   : R1 (Active only), R7, R8 (via pr_recalculate_gpa), R9
-- Author  : ntwari prince | ID: 20251SEN295
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS

    CURSOR student_cursor IS
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(*)
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.score IS NOT NULL
          ) >= p_min_graded;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR rec IN student_cursor LOOP

        pr_recalculate_gpa(
            rec.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students with changed GPA: ' || p_changed);
    DBMS_OUTPUT.PUT_LINE('Students with unchanged GPA: ' || p_unchanged);

END;
/

-- Test using the default parameter
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- Test using named notation with 3 graded courses

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report per course (instructor, seats left,
--           graded count, average, A-F distribution) and a total
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
--           (NULL = all departments)
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade)
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS

    -- Outer cursor: retrieves courses
    CURSOR course_cursor IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY course_code;

    -- Inner parameterized cursor: retrieves graded enrollments
    CURSOR enrollment_cursor (p_course_id NUMBER) IS
        SELECT grade, score
        FROM enrollments
        WHERE course_id = p_course_id
          AND score IS NOT NULL;

    v_course course_cursor%ROWTYPE;
    v_enrollment enrollment_cursor%ROWTYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- Department totals
    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('             AUCA COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('==============================================');

    IF p_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ALL');
    END IF;

    -- Open the outer cursor
    OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_total_courses := v_total_courses + 1;

        -- Reset course statistics
        v_graded_count := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats_left := fn_seats_left(v_course.course_id);

        -- Open the inner parameterized cursor
        OPEN enrollment_cursor(v_course.course_id);

        LOOP
            FETCH enrollment_cursor INTO v_enrollment;
            EXIT WHEN enrollment_cursor%NOTFOUND;

            v_graded_count := v_graded_count + 1;
            v_total_score := v_total_score + v_enrollment.score;

            -- Grade distribution
            CASE v_enrollment.grade
                WHEN 'A' THEN
                    v_a := v_a + 1;
                WHEN 'B' THEN
                    v_b := v_b + 1;
                WHEN 'C' THEN
                    v_c := v_c + 1;
                WHEN 'D' THEN
                    v_d := v_d + 1;
                WHEN 'F' THEN
                    v_f := v_f + 1;
                ELSE
                    NULL;
            END CASE;

        END LOOP;

        CLOSE enrollment_cursor;

        v_total_graded := v_total_graded + v_graded_count;

        -- Calculate average score
        IF v_graded_count > 0 THEN
            v_average_score := ROUND(
                v_total_score / v_graded_count, 2
            );
        ELSE
            v_average_score := 0;
        END IF;

        -- Display course information
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats Left: ' || v_seats_left
        );

        DBMS_OUTPUT.PUT_LINE(
            'Graded Students: ' || v_graded_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Average Score: ' || v_average_score
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grade Distribution: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

    END LOOP;

    CLOSE course_cursor;

    -- Department totals
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('             DEPARTMENT TOTALS');
    DBMS_OUTPUT.PUT_LINE('==============================================');

    DBMS_OUTPUT.PUT_LINE(
        'Total Courses: ' || v_total_courses
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Graded Enrollments: ' || v_total_graded
    );

    DBMS_OUTPUT.PUT_LINE('==============================================');

END;
/

-- Test using positional notation

SET SERVEROUTPUT ON;

BEGIN
    pr_course_report('Computer Science');
END;
/

-- Test using named notation

BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/

-- Test without an argument
-- This displays all courses
BEGIN
    pr_course_report;
END;
/