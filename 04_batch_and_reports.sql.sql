-- =====================================================================
-- PHASE 3: BATCH PROCESSING AND REPORTS WITH CURSORS
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- 3.1 pr_recalculate_all_gpas
-- Students with fewer than p_min_graded graded courses are skipped and
-- counted in neither OUT parameter.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_graded NUMBER;
    v_old    NUMBER;
    v_new    NUMBER;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR s IN (SELECT student_id
                FROM students
               WHERE status = 'Active'
               ORDER BY student_id) LOOP

        SELECT COUNT(*)
          INTO v_graded
          FROM enrollments
         WHERE student_id = s.student_id
           AND grade IS NOT NULL;

        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(s.student_id, v_old, v_new);

            IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Test: default, then named notation (p_min_graded => 3).
-- ROLLBACK after each call so both runs start from the same baseline
-- and can be compared with your Phase 0 GPA check.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1)  : changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
    ROLLBACK;

    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3)    : changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- 3.2 pr_course_report
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- Outer explicit cursor: courses of the department (NULL = all)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
          FROM courses
         WHERE p_department IS NULL
            OR department = p_department
         ORDER BY course_code;

    -- Inner cursor with a parameter: enrollments of one course
    CURSOR c_enr (p_course_id NUMBER) IS
        SELECT enrollment_id, score, grade
          FROM enrollments
         WHERE course_id = p_course_id;

    v_course     c_courses%ROWTYPE;

    v_graded     NUMBER;
    v_sum        NUMBER;
    v_a          NUMBER;
    v_b          NUMBER;
    v_c          NUMBER;
    v_d          NUMBER;
    v_f          NUMBER;
    v_avg        NUMBER;

    t_courses    NUMBER := 0;
    t_graded     NUMBER := 0;
    t_sum        NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' ||
                         NVL(p_department, 'All departments') || ' ===');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR e IN c_enr(v_course.course_id) LOOP
            IF e.grade IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + NVL(e.score, 0);
                v_a := v_a + CASE UPPER(e.grade) WHEN 'A' THEN 1 ELSE 0 END;
                v_b := v_b + CASE UPPER(e.grade) WHEN 'B' THEN 1 ELSE 0 END;
                v_c := v_c + CASE UPPER(e.grade) WHEN 'C' THEN 1 ELSE 0 END;
                v_d := v_d + CASE UPPER(e.grade) WHEN 'D' THEN 1 ELSE 0 END;
                v_f := v_f + CASE UPPER(e.grade) WHEN 'F' THEN 1 ELSE 0 END;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_avg := ROUND(v_sum / v_graded, 2);
        ELSE
            v_avg := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('   Instructor : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('   Seats left : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded ||
                             '   Average: ' || NVL(TO_CHAR(v_avg), 'n/a'));
        DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || ' B=' || v_b ||
                             ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

        t_courses := t_courses + 1;
        t_graded  := t_graded + v_graded;
        t_sum     := t_sum + v_sum;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--- TOTAL (' || NVL(p_department, 'All departments') ||
                         '): ' || t_courses || ' courses, ' || t_graded ||
                         ' graded, average ' ||
                         CASE WHEN t_graded > 0
                              THEN TO_CHAR(ROUND(t_sum / t_graded, 2))
                              ELSE 'n/a' END);
    DBMS_OUTPUT.PUT_LINE(' ');
END pr_course_report;
/

-- Tests: positional, named, and no argument
BEGIN
    pr_course_report('Computer Science');          -- positional
    pr_course_report(p_department => 'English');   -- named
    pr_course_report;                              -- all departments
END;
/
