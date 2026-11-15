-- ============================================================
-- File    : 04_batch_and_reports.sql
-- Phase 3 : Batch Processing and Reports with Cursors
-- Student : Melissa | ID: 28478
-- ============================================================
-- Two procedures using explicit and parameterised cursors.


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates GPA for all active students
--           who have at least p_min_graded graded courses
-- Params  : p_min_graded IN NUMBER   DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Rules   : R7, R8
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) AS
    v_old_gpa   NUMBER;
    v_new_gpa   NUMBER;
    v_graded    NUMBER;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    -- Cursor FOR loop over all active students
    FOR stu IN (
        SELECT student_id
          FROM students
         WHERE status = 'Active'
         ORDER BY student_id
    ) LOOP
        -- Count graded courses for this student
        SELECT COUNT(*) INTO v_graded
          FROM enrollments
         WHERE student_id = stu.student_id
           AND score IS NOT NULL;

        -- Only recalculate if student has enough graded courses
        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(stu.student_id, v_old_gpa, v_new_gpa);

            IF v_old_gpa <> v_new_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a detailed report of courses and their enrollments
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
--           (NULL means all departments)
-- Rules   : R3 (uses fn_seats_left)
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Uses an explicit outer cursor (OPEN/FETCH/CLOSE) over courses
-- and an inner parameterised cursor over each course's enrollments.
-- Grade distribution is counted with CASE inside the inner loop.

CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
) AS
    -- Outer cursor: courses filtered by department (or all if NULL)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
          FROM courses
         WHERE p_department IS NULL
            OR department = p_department
         ORDER BY course_id;

    -- Inner cursor: enrollments for a specific course
    CURSOR c_enrollments(p_cid courses.course_id%TYPE) IS
        SELECT enrollment_id, student_id, score, grade
          FROM enrollments
         WHERE course_id = p_cid
         ORDER BY enrollment_id;

    -- Row variable for the outer cursor
    v_course      c_courses%ROWTYPE;

    -- Variables for each course's stats
    v_seats_left   NUMBER;
    v_count_a      NUMBER := 0;
    v_count_b      NUMBER := 0;
    v_count_c      NUMBER := 0;
    v_count_d      NUMBER := 0;
    v_count_f      NUMBER := 0;
    v_graded       NUMBER := 0;
    v_sum_score    NUMBER := 0;
    v_enr_count    NUMBER := 0;

    -- Department totals
    v_total_courses NUMBER := 0;
    v_dept_enr      NUMBER := 0;
    v_dept_graded   NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  COURSE REPORT - ALL DEPARTMENTS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('  COURSE REPORT - ' || p_department);
    END IF;
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- Open the outer cursor (explicit OPEN/FETCH/CLOSE)
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- Reset counters for this course
        v_count_a := 0; v_count_b := 0; v_count_c := 0;
        v_count_d := 0; v_count_f := 0;
        v_graded   := 0; v_sum_score := 0; v_enr_count := 0;

        -- Print course header
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code
                             || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_course.instructor);

        -- Seats left using fn_seats_left
        v_seats_left := fn_seats_left(v_course.course_id);
        DBMS_OUTPUT.PUT_LINE('  Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));

        -- Inner loop: process enrollments for this course
        FOR enr IN c_enrollments(v_course.course_id) LOOP
            v_enr_count := v_enr_count + 1;

            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum_score := v_sum_score + enr.score;

                -- Grade distribution using CASE
                CASE enr.grade
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        -- Print enrollment summary
        DBMS_OUTPUT.PUT_LINE('  Enrollments: ' || v_enr_count);
        DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('  Avg Score  : '
                || ROUND(v_sum_score / v_graded, 2));
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Avg Score  : N/A');
        END IF;

        -- Grade distribution
        DBMS_OUTPUT.PUT_LINE('  Grades: A=' || v_count_a
             || ' B=' || v_count_b
             || ' C=' || v_count_c
             || ' D=' || v_count_d
             || ' F=' || v_count_f);

        -- Accumulate department totals
        v_total_courses := v_total_courses + 1;
        v_dept_enr := v_dept_enr + v_enr_count;
        v_dept_graded := v_dept_graded + v_graded;
    END LOOP;
    CLOSE c_courses;

    -- Department total
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Courses     : ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total Enrollments : ' || v_dept_enr);
    DBMS_OUTPUT.PUT_LINE('Total Graded      : ' || v_dept_graded);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ===========================================
-- Phase 3 tests
-- Student: Melissa | ID: 28478
-- ===========================================

PROMPT === pr_recalculate_all_gpas (default p_min_graded=1) ===
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPAs changed  : ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);
END;
/

PROMPT === pr_recalculate_all_gpas (named notation, p_min_graded=3) ===
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPAs changed  : ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);
END;
/

PROMPT === pr_course_report (positional - Computer Science) ===
EXEC pr_course_report('Computer Science');

PROMPT === pr_course_report (named notation - English) ===
EXEC pr_course_report(p_department => 'English');

PROMPT === pr_course_report (no argument - all departments) ===
EXEC pr_course_report;
