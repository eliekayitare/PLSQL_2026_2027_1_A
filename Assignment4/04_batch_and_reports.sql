-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 (Project): The AUCA Registrar Module
-- Phase 3 : Batch Processing and Reports with Cursors (20 pts)
-- Script  : 04_batch_and_reports.sql
-- Run as  : lecturer (XEPDB1), after 01_, 02_ and 03_ scripts
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Rule R9: no procedure below contains COMMIT or ROLLBACK.
-- The ROLLBACK statements in the test blocks belong to the
-- calling programs, not to the procedures.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED


-- ============================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has
--            at least p_min_graded graded courses
-- Params   : p_min_graded IN  NUMBER DEFAULT 1
--            p_changed    OUT NUMBER  (GPAs that changed)
--            p_unchanged  OUT NUMBER  (GPAs that stayed the same)
-- Uses     : pr_recalculate_gpa (a cursor FOR loop calls it once
--            per student)
-- Rules    : R7, R8 (the logging is done by pr_recalculate_gpa)
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    -- Active students with enough graded courses
    CURSOR c_students IS
        SELECT s.student_id
        FROM   students s
        WHERE  s.status = 'Active'
        AND   (SELECT COUNT(*)
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NOT NULL) >= p_min_graded
        ORDER BY s.student_id;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN c_students LOOP
        pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/


-- ============================================
-- PROCEDURE: pr_course_report
-- Purpose  : prints a report of the courses of a department
-- Params   : p_department IN courses.department%TYPE DEFAULT NULL
--            (NULL = all departments)
-- Prints   : per course: code and name, instructor, seats left,
--            number graded, average score, grade distribution
--            (A, B, C, D, F); at the end a department total line
-- Uses     : fn_seats_left, fn_letter_grade
-- Cursors  : explicit outer cursor (OPEN, FETCH, CLOSE) over the
--            courses; inner cursor with the parameter p_course_id
--            over the enrollments of each course
-- Rules    : R6 (grades come from fn_letter_grade)
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
) IS
    -- Outer cursor: the courses of the department (all when NULL)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM   courses
        WHERE  p_department IS NULL
           OR  department = p_department
        ORDER BY course_code;

    -- Inner cursor with a parameter: the enrollments of one course
    CURSOR c_enrollments (p_course_id enrollments.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;

    v_course         c_courses%ROWTYPE;

    -- Figures of the current course
    v_enrolled       NUMBER;
    v_graded         NUMBER;
    v_sum            NUMBER;
    v_count_a        NUMBER;
    v_count_b        NUMBER;
    v_count_c        NUMBER;
    v_count_d        NUMBER;
    v_count_f        NUMBER;

    -- Department totals
    v_total_courses  NUMBER := 0;
    v_total_enrolled NUMBER := 0;
    v_total_graded   NUMBER := 0;
    v_total_sum      NUMBER := 0;

    v_title          VARCHAR2(100);
BEGIN
    v_title := NVL(p_department, 'All departments');
    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('==================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;   -- right after the FETCH

        v_enrolled := 0;
        v_graded   := 0;
        v_sum      := 0;
        v_count_a  := 0;
        v_count_b  := 0;
        v_count_c  := 0;
        v_count_d  := 0;
        v_count_f  := 0;

        -- Inner cursor (with parameter) over this course's enrollments
        FOR r IN c_enrollments(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + r.score;

                CASE fn_letter_grade(r.score)
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    ELSE          v_count_f := v_count_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor    : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('  Seats left    : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('  Graded        : ' || v_graded || ' of ' || v_enrolled
                             || ' enrollments');
        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('  Average score : '
                                 || TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00'));
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Average score : no graded score yet');
        END IF;
        DBMS_OUTPUT.PUT_LINE('  Grades        : A=' || v_count_a || '  B=' || v_count_b
                             || '  C=' || v_count_c || '  D=' || v_count_d
                             || '  F=' || v_count_f);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');

        v_total_courses  := v_total_courses + 1;
        v_total_enrolled := v_total_enrolled + v_enrolled;
        v_total_graded   := v_total_graded + v_graded;
        v_total_sum      := v_total_sum + v_sum;
    END LOOP;
    CLOSE c_courses;

    -- Department total line
    IF v_total_courses = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No courses found for: ' || v_title);
    ELSE
        DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_title || ': ' || v_total_courses
                             || ' course(s), ' || v_total_enrolled || ' enrollments, '
                             || v_total_graded || ' graded, average score '
                             || CASE WHEN v_total_graded > 0
                                     THEN TO_CHAR(ROUND(v_total_sum / v_total_graded, 2),
                                                  'FM990.00')
                                     ELSE 'n/a'
                                END);
    END IF;
END pr_course_report;
/


-- ============================================================
-- TEST BLOCKS (the blocks that change data end with ROLLBACK)
-- ============================================================

-- ------------------------------------------------------------
-- Test 1: pr_recalculate_all_gpas with the DEFAULT p_min_graded (1)
-- (only the OUT parameters are named, so the default is used)
-- ------------------------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
    v_log_rows  NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed   => v_changed,
                            p_unchanged => v_unchanged);

    SELECT COUNT(*) INTO v_log_rows
    FROM   registrar_log
    WHERE  action = 'GPA_UPDATE';

    DBMS_OUTPUT.PUT_LINE('Default (p_min_graded = 1): changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA_UPDATE rows written to the log: ' || v_log_rows);
    ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Test 2: pr_recalculate_all_gpas with NAMED notation, p_min_graded => 3
-- ------------------------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
    v_log_rows  NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);

    SELECT COUNT(*) INTO v_log_rows
    FROM   registrar_log
    WHERE  action = 'GPA_UPDATE';

    DBMS_OUTPUT.PUT_LINE('Named (p_min_graded => 3): changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA_UPDATE rows written to the log: ' || v_log_rows);
    ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Cross-check with SQL (compare with the Phase 0 GPA check):
-- how many Active students have a stored GPA that differs from R7?
-- ------------------------------------------------------------
SELECT COUNT(*) AS differs_min_1_graded
FROM   students s
WHERE  s.status = 'Active'
AND    fn_student_average(s.student_id) IS NOT NULL
AND    s.gpa <> LEAST(ROUND(fn_student_average(s.student_id) / 25, 2), 4);

SELECT COUNT(*) AS differs_min_3_graded
FROM   students s
WHERE  s.status = 'Active'
AND   (SELECT COUNT(*)
       FROM   enrollments e
       WHERE  e.student_id = s.student_id
       AND    e.score IS NOT NULL) >= 3
AND    s.gpa <> LEAST(ROUND(fn_student_average(s.student_id) / 25, 2), 4);

-- ------------------------------------------------------------
-- Test 3: pr_course_report, POSITIONAL notation
-- ------------------------------------------------------------
BEGIN
    pr_course_report('Computer Science');
END;
/

-- ------------------------------------------------------------
-- Test 4: pr_course_report, NAMED notation
-- ------------------------------------------------------------
BEGIN
    pr_course_report(p_department => 'English');
END;
/

-- ------------------------------------------------------------
-- Test 5: pr_course_report, NO argument (all departments)
-- ------------------------------------------------------------
BEGIN
    pr_course_report;
END;
/

-- ============================================================
-- Checks: nothing was left behind and both procedures are VALID
-- ============================================================
SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows,
       (SELECT gpa FROM students WHERE student_id = 1050) AS gpa_1050
FROM   dual;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY object_name;
