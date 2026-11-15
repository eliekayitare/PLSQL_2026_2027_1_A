
-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Rules   : R7, R8
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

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

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r_student IN c_students LOOP

        pr_recalculate_gpa(
            r_student.student_id,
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
---TESTING---
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Students with changed GPA: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Students with unchanged GPA: ' || v_unchanged);
END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course enrollment and grade reports
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R3, R6
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================


CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               c.instructor,
               c.department,
               c.max_students
        FROM courses c
        WHERE p_department IS NULL
           OR LOWER(c.department) = LOWER(p_department)
        ORDER BY c.course_code;

    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course c_courses%ROWTYPE;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_seats NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_department_total NUMBER := 0;

BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        OPEN c_enrollments(v_course.course_id);

        DECLARE
            v_score NUMBER;
        BEGIN
            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_total_score := v_total_score + v_score;

                    CASE
                        WHEN v_score >= 90 THEN
                            v_a := v_a + 1;
                        WHEN v_score >= 80 THEN
                            v_b := v_b + 1;
                        WHEN v_score >= 70 THEN
                            v_c := v_c + 1;
                        WHEN v_score >= 60 THEN
                            v_d := v_d + 1;
                        ELSE
                            v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;
        END;

        CLOSE c_enrollments;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        v_seats := fn_seats_left(v_course.course_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code ||
                             ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Department: ' || v_course.department);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats);
        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' || NVL(TO_CHAR(v_average), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('A: ' || v_a ||
                             ' B: ' || v_b ||
                             ' C: ' || v_c ||
                             ' D: ' || v_d ||
                             ' F: ' || v_f);

        v_department_total := v_department_total + 1;
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_department_total);

END pr_course_report;
/
---TESTING---
BEGIN
    pr_course_report('Computer Science');
END;
/





