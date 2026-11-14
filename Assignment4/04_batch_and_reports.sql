-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 3: BATCH POCESSING AND REPORTS WITH CURSORS
-- Schema: ALAA
-- Author: [Alaa Balhusn] | ID: [28530]
-- ============================================================
-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPA for Active students
--           who have the required number of graded courses
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Returns : No return value
-- Rules   : R7, R8, R9
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    CURSOR c_active_students IS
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

    FOR student_rec IN c_active_students LOOP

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
-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course enrollment and grade reports
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : No return value
-- Rules   : R3, R5, R6, R9
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_course_department courses.department%TYPE;

    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_department_score NUMBER := 0;

BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses
        INTO v_course_id,
             v_course_code,
             v_course_name,
             v_instructor,
             v_course_department;

        EXIT WHEN c_courses%NOTFOUND;

        v_graded_count := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_total_courses := v_total_courses + 1;

        v_seats_left := fn_seats_left(v_course_id);

        OPEN c_enrollments(v_course_id);

        LOOP
            FETCH c_enrollments INTO v_score, v_grade;

            EXIT WHEN c_enrollments%NOTFOUND;

            IF v_score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + v_score;

                CASE v_grade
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
                END CASE;
            END IF;

        END LOOP;

        CLOSE c_enrollments;

        IF v_graded_count > 0 THEN
            v_average := ROUND(v_total_score / v_graded_count, 2);
            v_department_score := v_department_score + v_total_score;
            v_total_graded := v_total_graded + v_graded_count;
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code || ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats Left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Graded Enrollments: ' || v_graded_count);
        DBMS_OUTPUT.PUT_LINE('Average Score: ' || NVL(TO_CHAR(v_average), 'No grades'));
        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT REPORT TOTAL');
    DBMS_OUTPUT.PUT_LINE('Total Courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total Graded Enrollments: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall Average: ' ||
            ROUND(v_department_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall Average: No grades');
    END IF;

    DBMS_OUTPUT.PUT_LINE('====================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_enrollments%ISOPEN THEN
            CLOSE c_enrollments;
        END IF;

        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Report error: ' || SQLERRM);

END;
/
-- ===========================================
-- TESTING
-- ===========================================

SET SERVEROUTPUT ON;

-- Test 3.1: Default parameter
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- Test 3.1: Named notation with minimum 3 graded courses
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- Test 3.2: Positional notation
BEGIN
    pr_course_report('Computer Science');
END;
/

-- Test 3.2: Named notation
BEGIN
    pr_course_report(p_department => 'English');
END;
/

-- Test 3.2: No argument (all departments)
BEGIN
    pr_course_report;
END;
/
-- ============================================================
-- END OF PHASE 3
-- ============================================================