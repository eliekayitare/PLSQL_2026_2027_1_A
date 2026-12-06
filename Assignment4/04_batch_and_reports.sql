-- =====================================================================
-- Assignment 4
-- Script 4
-- GAJU Belyse | ID: 28915
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates GPAs for Active students meeting the minimum
--           graded-course count and tracks changed vs. unchanged counts
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Rules   : R7, R8 (via pr_recalculate_gpa), R9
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
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(e.score)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id) AS graded_count
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER  BY s.student_id)
    LOOP
        IF r.graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);

            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints course enrollment metrics, averages, and A-F grade
--           counts grouped by department, with department total lines
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade)
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
        FROM   courses
        WHERE  p_department IS NULL
           OR  department = p_department
        ORDER  BY department, course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;

    v_course        c_courses%ROWTYPE;
    v_curr_dept     courses.department%TYPE;
    v_courses_found NUMBER := 0;

    -- Per-course accumulators
    v_graded NUMBER;  v_sum NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

    -- Per-department accumulators
    t_courses NUMBER := 0; t_seats NUMBER := 0; t_graded NUMBER := 0;
    t_sum NUMBER := 0;
    t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0; t_d NUMBER := 0; t_f NUMBER := 0;

    PROCEDURE print_dept_total IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
        DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_curr_dept
            || ': ' || t_courses || ' course(s), seats left ' || t_seats
            || ', graded ' || t_graded
            || ', avg ' || CASE WHEN t_graded = 0 THEN '-'
                                ELSE TO_CHAR(ROUND(t_sum / t_graded, 2)) END
            || ' | A:' || t_a || ' B:' || t_b || ' C:' || t_c
            || ' D:' || t_d || ' F:' || t_f);
        DBMS_OUTPUT.PUT_LINE('');
        t_courses := 0; t_seats := 0; t_graded := 0; t_sum := 0;
        t_a := 0; t_b := 0; t_c := 0; t_d := 0; t_f := 0;
    END print_dept_total;

BEGIN
    DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: '
                         || NVL(p_department, 'ALL DEPARTMENTS') || ' ===');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_courses_found := v_courses_found + 1;

        IF v_curr_dept IS NULL OR v_curr_dept <> v_course.department THEN
            IF v_curr_dept IS NOT NULL THEN
                print_dept_total;
            END IF;
            v_curr_dept := v_course.department;
            DBMS_OUTPUT.PUT_LINE('>> Department: ' || v_curr_dept);
        END IF;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR e IN c_enrollments(v_course.course_id) LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + e.score;
            END IF;

            -- Derive letter grades from score via fn_letter_grade (R6) rather
            -- than trusting potentially stale values in enrollments.grade
            CASE fn_letter_grade(e.score)
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
            || RPAD(v_course.course_name, 30)
            || RPAD(NVL(v_course.instructor, '-'), 15)
            || 'seats left ' || LPAD(fn_seats_left(v_course.course_id), 3)
            || ' | graded ' || LPAD(v_graded, 2)
            || ' | avg ' || LPAD(CASE WHEN v_graded = 0 THEN '-'
                                      ELSE TO_CHAR(ROUND(v_sum / v_graded, 2)) END, 6)
            || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
            || ' D:' || v_d || ' F:' || v_f);

        t_courses := t_courses + 1;
        t_seats   := t_seats + fn_seats_left(v_course.course_id);
        t_graded  := t_graded + v_graded;
        t_sum     := t_sum + v_sum;
        t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
        t_d := t_d + v_d; t_f := t_f + v_f;
    END LOOP;
    CLOSE c_courses;

    IF v_courses_found = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
    ELSE
        print_dept_total;
    END IF;
END pr_course_report;
/

-- Compilation check
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- =====================================================================
-- Phase 3 tests
-- =====================================================================

-- Default threshold (p_min_graded => 1), followed by ROLLBACK so the next
-- test starts from the same baseline GPAs.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- 3.1 pr_recalculate_all_gpas (default, p_min_graded = 1) ---');
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || '   Unchanged: ' || v_unchanged);
END;
/

SELECT COUNT(*) AS gpa_updates_logged FROM registrar_log WHERE action = 'GPA_UPDATE';

SELECT s.student_id, s.gpa AS gpa_after_batch,
       LEAST(ROUND(fn_student_average(s.student_id) / 25, 2), 4) AS r7_gpa
FROM   students s
WHERE  fn_student_average(s.student_id) IS NOT NULL
AND    ABS(s.gpa - LEAST(ROUND(fn_student_average(s.student_id) / 25, 2), 4)) > 0.5;

ROLLBACK;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- 3.1 pr_recalculate_all_gpas (p_min_graded => 3) ---');
    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || '   Unchanged: ' || v_unchanged);
END;
/

ROLLBACK;

-- Report calls: positional, named, and default (all departments)
EXEC pr_course_report('Computer Science');
EXEC pr_course_report(p_department => 'English');
EXEC pr_course_report;