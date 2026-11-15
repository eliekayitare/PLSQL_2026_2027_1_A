-- =====================================================================
-- Phase 3: Batch Processing and Reports with Cursors
-- Project : AUCA Registrar Module (Assignment 4)
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- Run order: after 03_procedures.sql
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 50


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has at least
--            p_min_graded graded courses and counts how many GPAs changed
-- Params   : p_min_graded IN NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R7 and R8 (through pr_recalculate_gpa), R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT
            s.student_id,
            COUNT(e.score) AS graded_courses
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE s.status = 'Active'
        AND e.score IS NOT NULL
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded
    )
    LOOP

        pr_recalculate_gpa(
            student_rec.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;

    END LOOP;
END pr_recalculate_all_gpas;
/

SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose  : prints a report per course (instructor, seats left, number
--            graded, average score, grade distribution) and a department total
-- Params   : p_department IN VARCHAR2 DEFAULT NULL (NULL means all departments)
-- Rules    : R3 (seats left through fn_seats_left), R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor for courses.
    CURSOR c_courses IS
        SELECT
            course_id,
            course_code,
            course_name,
            instructor,
            department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    v_course c_courses%ROWTYPE;

    -- Inner cursor with a course ID parameter.
    CURSOR c_enrollments (
        p_course_id enrollments.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
        AND status = 'Active';

    -- Per-course totals.
    v_graded  NUMBER;
    v_sum     NUMBER;
    v_average NUMBER;
    v_seats   NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- Department totals.
    v_total_courses NUMBER := 0;
    v_total_graded  NUMBER := 0;
    v_total_sum     NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('       COURSE PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- Open the outer cursor.
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- Reset course totals.
        v_graded := 0;
        v_sum := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats := fn_seats_left(v_course.course_id);

        -- Process enrollments using the inner cursor.
        FOR enrollment_rec IN c_enrollments(v_course.course_id)
        LOOP

            IF enrollment_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + enrollment_rec.score;
            END IF;

            -- Grade distribution using CASE.
            CASE enrollment_rec.grade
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

        IF v_graded > 0 THEN
            v_average := ROUND(v_sum / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        -- Display course information.
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || NVL(TO_CHAR(v_seats), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Number graded: ' || v_graded
        );

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(v_average), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        -- Update department totals.
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded;
        v_total_sum := v_total_sum + v_sum;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    -- Close the outer cursor.
    CLOSE c_courses;

    -- Display department totals.
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('          DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('======================================');

    DBMS_OUTPUT.PUT_LINE(
        'Courses: ' || v_total_courses
    );

    DBMS_OUTPUT.PUT_LINE(
        'Number graded: ' || v_total_graded
    );

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average: ' ||
            ROUND(v_total_sum / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Grades: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('======================================');

END pr_course_report;
/

SHOW ERRORS;


-- =====================================================================
-- TEST 1: RECALCULATE ALL GPAs USING THE DEFAULT VALUE
-- Default p_min_graded = 1: every Active student with at least one graded course.
-- (The OUT parameters come after a defaulted parameter, so named notation is needed.)
-- =====================================================================

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPAs Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged: ' || v_unchanged);
END;
/

ROLLBACK;


-- =====================================================================
-- TEST 2: RECALCULATE STUDENTS WITH AT LEAST 3 GRADES (named notation)
-- =====================================================================

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPAs Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs Unchanged: ' || v_unchanged);
END;
/

ROLLBACK;


-- =====================================================================
-- TEST 3: COMPUTER SCIENCE REPORT (positional notation)
-- =====================================================================

BEGIN
    pr_course_report('Computer Science');
END;
/


-- =====================================================================
-- TEST 4: ENGLISH REPORT (named notation)
-- =====================================================================

BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/


-- =====================================================================
-- TEST 5: ALL DEPARTMENTS REPORT (default parameter)
-- =====================================================================

BEGIN
    pr_course_report;
END;
/