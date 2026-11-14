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

 
-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Returns : nothing; p_message = 'Score saved: 87.5 (B)' or a rejection text
-- Rules   : R5, R6, R8, R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A lookup first collects the student, course and old score for the log (it may find
-- nothing, which is fine). Scores outside 0-100 are rejected. Otherwise the score is
-- rounded with pr_round_score, the grade comes from fn_letter_grade, and SQL%ROWCOUNT
-- (read right after the UPDATE) tells whether the enrollment ID existed.
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_score   enrollments.score%TYPE := p_score;
    v_student enrollments.student_id%TYPE;
    v_course  enrollments.course_id%TYPE;
    v_old     enrollments.score%TYPE;
    v_grade   enrollments.grade%TYPE;
BEGIN
    BEGIN
        SELECT student_id, course_id, score
        INTO   v_student, v_course, v_old
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;
 
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student, v_course,
                      'Enrollment ' || p_enrollment_id || ': score ' || NVL(TO_CHAR(p_score), 'NULL')
                      || ' is outside 0-100');
        p_message := 'Rejected: score must be between 0 and 100 (score unchanged)';
    ELSE
        pr_round_score(v_score);
        v_grade := fn_letter_grade(v_score);
 
        UPDATE enrollments
        SET    score = v_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;
 
        IF SQL%ROWCOUNT = 0 THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL,
                          'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
        ELSE
            pr_log_action('SCORE', v_student, v_course,
                          'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old), 'none')
                          || ' -> ' || v_score);
            p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
        END IF;
    END IF;
END pr_record_score;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA from the graded scores
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Returns : nothing; both OUT parameters carry the GPA before and after
-- Rules   : R7, R8, R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- GPA = fn_student_average / 25, rounded to 2 decimals and capped at 4.00. When the
-- student has nothing graded the average is NULL, so nothing changes and both OUT
-- parameters return the current GPA. The update and the log row only happen on a change.
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
    v_avg NUMBER;
BEGIN
    SELECT gpa
    INTO   v_old
    FROM   students
    WHERE  student_id = p_student_id;
 
    v_new := v_old;
    v_avg := fn_student_average(p_student_id);
 
    IF v_avg IS NOT NULL THEN
        v_new := LEAST(ROUND(v_avg / 25, 2), 4);
 
        IF v_old IS NULL OR v_new <> v_old THEN
            UPDATE students
            SET    gpa = v_new
            WHERE  student_id = p_student_id;
 
            pr_log_action('GPA_UPDATE', p_student_id, NULL,
                          'GPA ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
        END IF;
    END IF;
 
    p_old_gpa := v_old;
    p_new_gpa := v_new;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/
