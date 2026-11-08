--author justine_28782
CREATE OR REPLACE PROCEDURE pr_log_action (
p_action IN registrar_log.action%TYPE,
p_student_id IN registrar_log.student_id%TYPE,
p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
p_details IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
INSERT INTO REGISTRAR_LOG (log_id, action, student_id, course_id, details)
VALUES (REGISTRAR_LOG_SEQ.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check VARCHAR2(50);
    v_sname VARCHAR2(100);
    v_ccode courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    v_sname := fn_student_name(p_student_id);
    
    IF v_check = 'OK' THEN
        SELECT course_code INTO v_ccode FROM courses WHERE course_id = p_course_id;
        
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Successfully enrolled');
        p_message := 'Enrolled: ' || v_sname || ' in ' || v_ccode;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_rounded       enrollments.score%TYPE := p_score;
    v_grade         enrollments.grade%TYPE;
    v_sid           enrollments.student_id%TYPE;
    v_cid           enrollments.course_id%TYPE;
    v_old           enrollments.score%TYPE;
BEGIN
    BEGIN
        SELECT student_id, course_id, score INTO v_sid, v_cid, v_old 
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        v_sid := NULL; v_cid := NULL; v_old := NULL;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_sid, v_cid, 'Score out of range: ' || NVL(TO_CHAR(p_score), 'none'));
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    pr_round_score(v_rounded);
    v_grade := fn_letter_grade(v_rounded);

    UPDATE enrollments 
    SET score = v_rounded, grade = v_grade 
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
        p_message := 'Rejected, enrollment not found';
    ELSE
        pr_log_action('SCORE', v_sid, v_cid, 'Old: ' || NVL(TO_CHAR(v_old), 'none') || ', New: ' || v_rounded);
        p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg  NUMBER;
    v_calc NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    v_avg := fn_student_average(p_student_id);
    
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    v_calc := ROUND(LEAST(v_avg / 25, 4.00), 2);
    p_new_gpa := v_calc;

    IF p_old_gpa IS NULL OR p_old_gpa != p_new_gpa THEN
        UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'none') || ', New GPA: ' || p_new_gpa);
    END IF;
END pr_recalculate_gpa;
/

SET SERVEROUTPUT ON;
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Score value before rounding call: ' || v_test_score);
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Score value after rounding call : ' || v_test_score);
END;
/