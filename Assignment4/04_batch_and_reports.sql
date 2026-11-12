-- Name: NZIZA Ian | ID: 29188

SET SERVEROUTPUT ON

-- ============================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : updates the GPA of all Active students
-- Params  : p_min_graded IN, p_changed OUT, p_unchanged OUT
-- Rules   : R1, R7, R8, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r IN (SELECT s.student_id
              FROM students s
              WHERE s.status = 'Active'
                AND (SELECT COUNT(*)
                     FROM enrollments e
                     WHERE e.student_id = s.student_id
                       AND e.score IS NOT NULL) >= p_min_graded
              ORDER BY s.student_id)
    LOOP
        pr_recalculate_gpa(r.student_id, v_old, v_new);
        IF v_old = v_new THEN
            p_unchanged := p_unchanged + 1;
        ELSE
            p_changed := p_changed + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ============================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report for each course
-- Params  : p_department IN (NULL = all)
-- Rules   : R3, R6
-- ============================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN departments.department_name%TYPE DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               emp.first_name || ' ' || emp.last_name AS instructor
        FROM courses c
        JOIN departments d ON d.department_id = c.department_id
        LEFT JOIN employees emp ON emp.employee_id = c.instructor_id
        WHERE p_department IS NULL
           OR d.department_name = p_department
        ORDER BY c.course_code;

    CURSOR c_scores (p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_id   courses.course_id%TYPE;
    v_code        courses.course_code%TYPE;
    v_name        courses.course_name%TYPE;
    v_instructor  VARCHAR2(200);
    v_graded      NUMBER;
    v_total_score NUMBER;
    v_a           NUMBER;
    v_b           NUMBER;
    v_c           NUMBER;
    v_d           NUMBER;
    v_f           NUMBER;
    v_courses     NUMBER := 0;
    v_dept_graded NUMBER := 0;
    v_dept_total  NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'All departments'));

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_code, v_name, v_instructor;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR r IN c_scores(v_course_id) LOOP
            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + r.score;
                CASE fn_letter_grade(r.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(v_code || ' - ' || v_name
            || ' | Instructor: ' || NVL(v_instructor, 'n/a')
            || ' | Seats left: ' || fn_seats_left(v_course_id)
            || ' | Graded: ' || v_graded
            || ' | Average: ' || CASE WHEN v_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_total_score / v_graded, 2)) END
            || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

        v_courses := v_courses + 1;
        v_dept_graded := v_dept_graded + v_graded;
        v_dept_total := v_dept_total + v_total_score;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_courses || ' courses | Graded: ' || v_dept_graded
        || ' | Average: ' || CASE WHEN v_dept_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_dept_total / v_dept_graded, 2)) END);
END pr_course_report;
/

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default: changed=' || v_changed || ' unchanged=' || v_unchanged);
    ROLLBACK;

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (p_min_graded => 3): changed=' || v_changed || ' unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/
