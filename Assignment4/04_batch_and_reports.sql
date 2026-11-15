CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    CURSOR c_students IS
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

    FOR student_rec IN c_students LOOP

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
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed GPAs: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged GPAs: ' || v_unchanged);
END;
/


- PROCEDURE: pr_course_report
-- Purpose: Prints a per-course report with grade distribution.
-- Parameter: p_department IN VARCHAR2 DEFAULT NULL (NULL means all departments).
-- Rules: R3 (via fn_seats_left), R6.
-- Author: Rawan Omer | ID: 28526
 
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               NVL(instructor, 'No instructor') AS instructor
        FROM courses
        WHERE p_department IS NULL OR department = p_department
        ORDER BY course_code;
 
    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;
 
    v_course c_courses%ROWTYPE;
    v_graded NUMBER;
    v_sum NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    t_courses NUMBER := 0;
    t_graded NUMBER := 0;
    t_sum NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        '=== Course report: ' || NVL(p_department, 'All departments') || ' ==='
    );
 
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;
 
        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
 
        FOR r IN c_enr(v_course.course_id) LOOP
            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + r.score;
 
                CASE fn_letter_grade(r.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;
 
        t_courses := t_courses + 1;
        t_graded := t_graded + v_graded;
        t_sum := t_sum + v_sum;
 
        DBMS_OUTPUT.PUT_LINE(
            v_course.course_code || ' - ' || v_course.course_name
            || ' | Instructor: ' || v_course.instructor
            || ' | Seats left: ' || fn_seats_left(v_course.course_id)
            || ' | Graded: ' || v_graded
            || ' | Avg: ' ||
               CASE WHEN v_graded = 0 THEN 'n/a'
                    ELSE TO_CHAR(ROUND(v_sum / v_graded, 2)) END
            || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
            || ' D:' || v_d || ' F:' || v_f
        );
    END LOOP;
    CLOSE c_courses;
 
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL (' || NVL(p_department, 'All') || '): courses=' || t_courses
        || ', graded=' || t_graded
        || ', average=' ||
           CASE WHEN t_graded = 0 THEN 'n/a'
                ELSE TO_CHAR(ROUND(t_sum / t_graded, 2)) END
    );
END pr_course_report;
/
 
SELECT DISTINCT department FROM courses;
 
-- Tests for pr_recalculate_all_gpas
SET SERVEROUTPUT ON
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE(
        'Default: changed=' || v_changed || ' unchanged=' || v_unchanged
    );
    ROLLBACK;
 
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE(
        'p_min_graded=3: changed=' || v_changed
        || ' unchanged=' || v_unchanged
    );
    ROLLBACK;
END;
/

BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/