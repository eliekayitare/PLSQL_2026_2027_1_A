-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts a row into REGISTRAR_LOG
-- Params  : p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER DEFAULT NULL, p_details IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R8
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================


CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END;
/
-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : None (updates the IN OUT parameter)
-- Rules   : R5
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/
-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student, applying business rules, and logs the result
-- Params  : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE, p_message OUT VARCHAR2
-- Returns : None (returns status message in OUT parameter)
-- Rules   : R1, R2, R3, R4, R8
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check VARCHAR2(50);
    v_name  VARCHAR2(100);
    v_code  VARCHAR2(20);
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        v_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
        p_message := 'Enrolled: ' || v_name || ' in ' || v_code;
        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        p_message := 'Rejected: ' || v_check;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
    END IF;
END;
/
-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records a score, updates the grade, and logs the change
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE, p_score IN NUMBER, p_message OUT VARCHAR2
-- Returns : None (returns status message in OUT parameter)
-- Rules   : R5, R6, R8
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_old_score NUMBER;
    v_new_score NUMBER;
    v_letter    VARCHAR2(2);
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged';
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Invalid score: ' || p_score);
        RETURN;
    END IF;

    v_new_score := p_score;
    pr_round_score(v_new_score);
    v_letter := fn_letter_grade(v_new_score);

    BEGIN
        SELECT score INTO v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected, enrollment not found';
            pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
            RETURN;
    END;

    UPDATE enrollments SET score = v_new_score, grade = v_letter
    WHERE enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' || v_new_score || ' (' || v_letter || ')';
    pr_log_action('SCORE', NULL, NULL, 'Enrollment ' || p_enrollment_id || ': ' || v_old_score || ' -> ' || v_new_score);
END;
/
-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and updates a student's GPA
-- Params  : p_student_id IN students.student_id%TYPE, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
-- Returns : None (returns old and new GPA in OUT parameters)
-- Rules   : R7, R8
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_avg NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    v_avg := fn_student_average(p_student_id);
    
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
    ELSE
        p_new_gpa := LEAST(4.00, ROUND(v_avg / 25, 2));
        IF p_new_gpa != p_old_gpa THEN
            UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
            pr_log_action('GPA_UPDATE', p_student_id, NULL, p_old_gpa || ' -> ' || p_new_gpa);
        END IF;
    END IF;
END;
/

-- Test query for procedures (phase 2)
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Original: 87.3 | Rounded: ' || v_test_score);
END;
/