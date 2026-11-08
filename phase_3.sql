--author justine_28782
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
 v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
v_count NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

FOR r_stud IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
SELECT COUNT(*) INTO v_count FROM enrollments 
WHERE student_id = r_stud.student_id AND score IS NOT NULL;
IF v_count >= p_min_graded THEN
pr_recalculate_gpa(r_stud.student_id, v_old, v_new);
IF NVL(v_old, -1) != NVL(v_new, -1) THEN
p_changed := p_changed + 1;
ELSE
p_unchanged := p_unchanged + 1;
END IF;
END IF;
END LOOP;
END pr_recalculate_all_gpas;
/

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
 CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor
FROM courses
WHERE p_department IS NULL OR department = p_department;
CURSOR c_enr (cp_course_id NUMBER) IS
SELECT score, grade FROM enrollments WHERE course_id = cp_course_id AND status = 'Active';
v_cid courses.course_id%TYPE;
v_code courses.course_code%TYPE;
v_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_seats_left NUMBER;
v_graded     NUMBER;
v_sum_score  NUMBER;
v_avg_score  NUMBER;
v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
v_total_active_enr NUMBER := 0;
BEGIN
 DBMS_OUTPUT.PUT_LINE('ADMINISTRATIVE DATA REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
OPEN c_courses;
LOOP
FETCH c_courses INTO v_cid, v_code, v_name, v_instructor;
EXIT WHEN c_courses%NOTFOUND;
v_seats_left := fn_seats_left(v_cid);
v_graded := 0; v_sum_score := 0;
v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
FOR r_e IN c_enr(v_cid) LOOP
v_total_active_enr := v_total_active_enr + 1;
IF r_e.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum_score := v_sum_score + r_e.score;
CASE r_e.grade
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
WHEN 'F' THEN v_f := v_f + 1;
ELSE NULL;
END CASE;
END IF;
END LOOP;
v_avg_score := CASE WHEN v_graded > 0 THEN ROUND(v_sum_score / v_graded, 2) ELSE 0 END;

DBMS_OUTPUT.PUT_LINE('Code: ' || v_code || ' | Name: ' || v_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || NVL(v_instructor, 'Unassigned') || ' | Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
IF v_graded = 0 THEN
DBMS_OUTPUT.PUT_LINE('Graded: N/A | Avg Score: N/A');
ELSE
DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded || ' | Avg Score: ' || v_avg_score);
END IF;
DBMS_OUTPUT.PUT_LINE('Distribution: A('||v_a||') B('||v_b||') C('||v_c||') D('||v_d||') F('||v_f||')');
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
END LOOP;
CLOSE c_courses;
DBMS_OUTPUT.PUT_LINE('AGGREGATED DEPARTMENT ACTIVE ENROLLMENT TOTAL: ' || v_total_active_enr);
END pr_course_report;
/

SET SERVEROUTPUT ON;
DECLARE
    v_chg NUMBER;
    v_unc NUMBER;
BEGIN
pr_recalculate_all_gpas(p_changed => v_chg, p_unchanged => v_unc);
DBMS_OUTPUT.PUT_LINE('Batch 1 (Default): Changed=' || v_chg || ', Unchanged=' || v_unc);
ROLLBACK;
pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_chg, p_unchanged => v_unc);
DBMS_OUTPUT.PUT_LINE('Batch 2 (p_min_graded => 3): Changed=' || v_chg || ', Unchanged=' || v_unc);
ROLLBACK;
 pr_course_report('Computer Science');
 pr_course_report(p_department => 'English');
pr_course_report;
ROLLBACK;
END;
/