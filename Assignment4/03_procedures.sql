SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Returns : nothing (procedure)
-- Rules   : R8, R9 (no COMMIT or ROLLBACK)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- USER and SYSDATE are written explicitly so the log always shows who did what and when.
-- Every other procedure of the module logs through this one.
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back in the same variable
-- Params  : p_score IN OUT NUMBER
-- Returns : nothing (the rounded value comes back in p_score)
-- Rules   : R5, R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Doubling the score, rounding to a whole number and halving gives the nearest 0.5
-- (87.3 -> 174.6 -> 175 -> 87.5). A NULL stays NULL.
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
 
-- Test block for pr_round_score: the variable holds 87.3 before and 87.5 after the call
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course when every rule passes, and logs the outcome
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Returns : nothing; p_message = 'Enrolled: [name] in [code]' or 'Rejected: [reason]'
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- All rule checking is delegated to fn_can_enroll, all logging to pr_log_action.
-- DUP_VAL_ON_INDEX is a safety net for the UNIQUE(student_id, course_id) constraint.
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_result VARCHAR2(50);
    v_code   courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);
 
    IF v_result = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), NULL, NULL, 'Active');
 
        SELECT course_code
        INTO   v_code
        FROM   courses
        WHERE  course_id = p_course_id;
 
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
        p_message := 'Rejected: ALREADY ENROLLED';
    WHEN OTHERS THEN
        p_message := 'Error: ' || SQLERRM;
END pr_enroll_student;
/