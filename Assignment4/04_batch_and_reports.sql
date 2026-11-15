-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Loops through all active students and recalculates their GPAs
-- Params  : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Returns : None (returns counts in OUT parameters)
-- Rules   : R7, R8
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_graded_count NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r_stu IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        SELECT COUNT(*) INTO v_graded_count 
        FROM enrollments WHERE student_id = r_stu.student_id AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r_stu.student_id, v_old_gpa, v_new_gpa);
            IF v_old_gpa != v_new_gpa THEN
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
-- Purpose : Prints a report of courses and grade distributions using cursors
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R3, R6
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE (p_department IS NULL OR department = p_department);
        
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT grade FROM enrollments WHERE course_id = cp_course_id AND score IS NOT NULL;
        
    v_grade enrollments.grade%TYPE;
    v_total_students NUMBER;
    v_graded NUMBER;
    v_avg NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- COURSE REPORT ---');
    
    FOR r_course IN c_courses LOOP
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        v_graded := 0;
        
        SELECT COUNT(*) INTO v_total_students FROM enrollments WHERE course_id = r_course.course_id AND status = 'Active';
        SELECT ROUND(AVG(score), 1) INTO v_avg FROM enrollments WHERE course_id = r_course.course_id AND score IS NOT NULL;
        
        OPEN c_enrollments(r_course.course_id);
        LOOP
            FETCH c_enrollments INTO v_grade;
            EXIT WHEN c_enrollments%NOTFOUND;
            v_graded := v_graded + 1;
            IF v_grade = 'A' THEN v_a := v_a + 1;
            ELSIF v_grade = 'B' THEN v_b := v_b + 1;
            ELSIF v_grade = 'C' THEN v_c := v_c + 1;
            ELSIF v_grade = 'D' THEN v_d := v_d + 1;
            ELSIF v_grade = 'F' THEN v_f := v_f + 1;
            END IF;
        END LOOP;
        CLOSE c_enrollments;
        
        DBMS_OUTPUT.PUT_LINE(r_course.course_code || ' - ' || r_course.course_name || ' | Seats: ' || fn_seats_left(r_course.course_id));
        DBMS_OUTPUT.PUT_LINE('  Graded: ' || v_graded || ' | Avg: ' || NVL(TO_CHAR(v_avg), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Grades: A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
        DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    END LOOP;
END;
/