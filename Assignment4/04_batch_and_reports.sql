-- ===========================================
-- script  : 04_batch_and_reports
-- purpose : batch GPA recalculation and course/department report using cursors
-- rules   : r7, r8, r9
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- ===========================================
-- procedure : pr_recalculate_all_gpas
-- purpose   : iterates over Active students with enough graded scores
--             and calls pr_recalculate_gpa for each
-- params    : p_min_graded IN NUMBER DEFAULT 1,
--             p_changed    OUT NUMBER,
--             p_unchanged  OUT NUMBER
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    CURSOR c_active IS
        SELECT student_id
          FROM students
         WHERE status = 'Active';

    v_graded_count NUMBER;
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN c_active LOOP
        SELECT COUNT(*)
          INTO v_graded_count
          FROM enrollments
         WHERE student_id = r.student_id
           AND score IS NOT NULL;

        IF v_graded_count >= NVL(p_min_graded, 1) THEN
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

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default threshold: changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);

    pr_recalculate_all_gpas(3, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('At least 3 graded: changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
END;
/

-- ===========================================
-- procedure : pr_course_report
-- purpose   : prints a per-course summary (enrollment count, grade breakdown,
--             average score) filtered by department; NULL shows all departments
-- params    : p_department IN VARCHAR2 DEFAULT NULL
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
          FROM courses
         WHERE p_department IS NULL OR department = p_department
         ORDER BY department, course_code;

    CURSOR c_enrollments (p_cid courses.course_id%TYPE) IS
        SELECT score, grade
          FROM enrollments
         WHERE course_id = p_cid
           AND status = 'Active';

    -- per-course accumulators
    v_total     NUMBER;
    v_graded    NUMBER;
    v_score_sum NUMBER;
    v_average   NUMBER;
    v_a         NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

    -- department-level accumulators
    d_courses   NUMBER := 0;
    d_graded    NUMBER := 0;
    d_score_sum NUMBER := 0;
    d_a         NUMBER := 0; d_b NUMBER := 0; d_c NUMBER := 0;
    d_d         NUMBER := 0; d_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');

    FOR r_course IN c_courses LOOP
        v_total     := 0;  v_graded := 0;  v_score_sum := 0;
        v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

        FOR r_enr IN c_enrollments(r_course.course_id) LOOP
            v_total := v_total + 1;

            IF r_enr.score IS NOT NULL THEN
                v_graded    := v_graded + 1;
                v_score_sum := v_score_sum + r_enr.score;
            END IF;

            CASE r_enr.grade
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        v_average := CASE WHEN v_graded > 0
                          THEN ROUND(v_score_sum / v_graded, 2)
                          ELSE NULL END;

        DBMS_OUTPUT.PUT_LINE(
            r_course.course_code || ' - ' || r_course.course_name ||
            ' | Instructor: ' || NVL(r_course.instructor, 'N/A') ||
            ' | Seats left: ' || NVL(TO_CHAR(fn_seats_left(r_course.course_id)), 'N/A') ||
            ' | Graded: ' || v_graded || '/' || v_total ||
            ' | Avg: ' || NVL(TO_CHAR(v_average), 'N/A') ||
            ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
            ' D:' || v_d || ' F:' || v_f
        );

        d_courses   := d_courses + 1;
        d_graded    := d_graded + v_graded;
        d_score_sum := d_score_sum + NVL(v_score_sum, 0);
        d_a := d_a + v_a; d_b := d_b + v_b; d_c := d_c + v_c;
        d_d := d_d + v_d; d_f := d_f + v_f;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Total: courses=' || d_courses || ', graded=' || d_graded ||
        ', avg=' || CASE WHEN d_graded > 0
                         THEN TO_CHAR(ROUND(d_score_sum / d_graded, 2))
                         ELSE 'N/A' END ||
        ' | A:' || d_a || ' B:' || d_b || ' C:' || d_c ||
        ' D:' || d_d || ' F:' || d_f
    );
END pr_course_report;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COMPUTER SCIENCE =====');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('===== ALL DEPARTMENTS =====');
    pr_course_report;
END;
/
