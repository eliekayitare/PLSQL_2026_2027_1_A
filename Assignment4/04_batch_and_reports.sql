-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students with enough graded courses
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Returns : None
-- Rules   : R7, R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
) IS
    v_graded_count NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR stu IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        SELECT COUNT(*) INTO v_graded_count
        FROM enrollments
        WHERE student_id = stu.student_id AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(stu.student_id, v_old_gpa, v_new_gpa);

            IF v_new_gpa != v_old_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

SET SERVEROUTPUT ON;
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default test -> Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named test (min 3) -> Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
    ROLLBACK;
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints a detailed report for courses in a department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R3, R6
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE (p_department IS NULL OR department = p_department)
        ORDER BY course_code;

    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id AND score IS NOT NULL;

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_seats NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_avg NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_dept_total_enrolled NUMBER := 0;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR enr IN c_enrollments(v_course_id) LOOP
            v_graded := v_graded + 1;
            v_total_score := v_total_score + enr.score;

            CASE fn_letter_grade(enr.score)
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
            END CASE;
        END LOOP;

        v_seats := fn_seats_left(v_course_id);
        v_dept_total_enrolled := v_dept_total_enrolled + v_graded;

        IF v_graded > 0 THEN
            v_avg := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_avg := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code || ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_instructor || ' | Seats left: ' || NVL(TO_CHAR(v_seats), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Graded: ' || v_graded || ' | Average: ' || NVL(TO_CHAR(v_avg), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Grades -> A: ' || v_a || ' | B: ' || v_b || ' | C: ' || v_c || ' | D: ' || v_d || ' | F: ' || v_f);
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--- Total graded in ' || NVL(p_department, 'all departments') || ': ' || v_dept_total_enrolled || ' ---');
END pr_course_report;
/

SET SERVEROUTPUT ON;
BEGIN
    pr_course_report('Computer Science');
    DBMS_OUTPUT.PUT_LINE('');
    pr_course_report(p_department => 'English');
    DBMS_OUTPUT.PUT_LINE('');
    pr_course_report;
END;
/

