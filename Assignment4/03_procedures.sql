-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts a row into the REGISTRAR_LOG table to audit an action.
-- Parameters  : p_action IN VARCHAR2
--           p_student_id IN NUMBER
--           p_course_id IN NUMBER DEFAULT NULL
--           p_details IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id IN NUMBER DEFAULT NULL,
    p_details IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO REGISTRAR_LOG (
        log_id, 
        action, 
        student_id, 
        course_id, 
        details
    ) VALUES (
        REGISTRAR_LOG_SEQ.NEXTVAL, 
        p_action, 
        p_student_id, 
        p_course_id, 
        p_details
    );
    
END pr_log_action;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : None
-- Rules   : R5
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

SET SERVEROUTPUT ON;
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before call: ' || v_test_score);
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('After call : ' || v_test_score);
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Validates, rounds, and records a score, then logs the action
-- Params  : p_enrollment_id IN NUMBER
--           p_score IN NUMBER
--           p_message OUT VARCHAR2
-- Returns : None
-- Rules   : R5, R6, R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
) IS
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_new_score NUMBER;
    v_new_grade VARCHAR2(5);
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Score ' || p_score || ' out of range for enrollment ' || p_enrollment_id);
        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;
    END IF;

    SELECT score, student_id, course_id
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    v_new_score := p_score;
    pr_round_score(v_new_score);
    v_new_grade := fn_letter_grade(v_new_score);

    UPDATE enrollments
    SET score = v_new_score,
        grade = v_new_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: Enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id, 'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' | New score: ' || v_new_score);
        p_message := 'Score saved: ' || v_new_score || ' (' || v_new_grade || ')';
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: Enrollment not found';
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA using R7 and logs any change
-- Params  : p_student_id IN NUMBER
--           p_old_gpa OUT NUMBER
--           p_new_gpa OUT NUMBER
-- Returns : None
-- Rules   : R7, R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa OUT NUMBER,
    p_new_gpa OUT NUMBER
) IS
    v_avg NUMBER;
    v_current_gpa students.gpa%TYPE;
BEGIN
    SELECT gpa INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;

    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);

    IF p_new_gpa != v_current_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old GPA: ' || v_current_gpa || ' | New GPA: ' || p_new_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id IN NUMBER,
    p_message OUT VARCHAR2
) IS
    v_can_enroll VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code VARCHAR2(20);
BEGIN
    v_can_enroll := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_can_enroll = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        SELECT fn_student_name(p_student_id) INTO v_student_name FROM dual;
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_can_enroll);
        p_message := 'Rejected: ' || v_can_enroll;
    END IF;
END pr_enroll_student;
/