-- INSY 8311 - Assignment 4: registrar procedures
-- These procedures do the writes; the caller remains responsible for COMMIT or ROLLBACK.
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts one audit row for a registrar action.
-- Params  : p_action IN registrar_log.action%TYPE,
--           p_student_id IN registrar_log.student_id%TYPE,
--           p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
--           p_details IN registrar_log.details%TYPE DEFAULT NULL
-- Returns : None
-- Rules   : R8; no COMMIT or ROLLBACK (R9).
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
    -- Let the column defaults fill in the database user and timestamp.
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds an input score to the nearest half point.
-- Params  : p_score IN OUT NUMBER
-- Returns : Rounded score through p_score
-- Rules   : R5; no COMMIT or ROLLBACK (R9).
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    -- Scale to half-point units, round, then scale back.
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Validates and inserts a course enrollment.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE,
--           p_message OUT VARCHAR2
-- Returns : Enrollment result through p_message
-- Rules   : R1-R4 eligibility, R8 logging, R9 transaction control.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_reason VARCHAR2(30);
    v_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Use the helper's first failure message for both the log and caller.
    v_reason := fn_can_enroll(p_student_id, p_course_id);
    IF v_reason = 'OK' THEN
        SELECT first_name, last_name INTO v_name, v_last_name
        FROM students WHERE student_id = p_student_id;
        SELECT course_code INTO v_course_code
        FROM courses WHERE course_id = p_course_id;

        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                 enrollment_date, status, grade, score)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                SYSDATE, 'Active', NULL, NULL);
        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled ' || v_name || ' ' || v_last_name || ' in ' || v_course_code);
        p_message := 'Enrolled: ' || v_name || ' ' || v_last_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_reason);
        p_message := 'Rejected: ' || v_reason;
    END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Validates, rounds and stores an enrollment score and grade.
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--           p_score IN NUMBER, p_message OUT VARCHAR2
-- Returns : Result message through p_message
-- Rules   : R5, R6, R8, R9.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
BEGIN
    -- Reject out-of-range values before rounding or updating the row.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN v_student_id := NULL; v_course_id := NULL;
        END;
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': score outside 0-100 (' || p_score || ')');
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL,
                          'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected: enrollment not found';
            RETURN;
    END;

    -- Keep rounding in one place so all score entry follows R5.
    pr_round_score(v_score);
    UPDATE enrollments
    SET score = v_score, grade = fn_letter_grade(v_score)
    WHERE enrollment_id = p_enrollment_id;
    -- Check the DML result immediately; no row means the ID was not found.
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
        RETURN;
    END IF;
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old_score), 'NULL')
                  || ' -> ' || TO_CHAR(v_score));
    p_message := 'Score saved: '
                 || CASE WHEN v_score = TRUNC(v_score)
                         THEN TO_CHAR(v_score, 'FM990')
                         ELSE TO_CHAR(v_score, 'FM990.0') END
                 || ' (' || fn_letter_grade(v_score) || ')';
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Applies the R7 GPA formula to one student's graded scores.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_old_gpa OUT students.gpa%TYPE, p_new_gpa OUT students.gpa%TYPE
-- Returns : Old and resulting GPA through OUT parameters
-- Rules   : R7, R8, R9.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_new_gpa := p_old_gpa;
    v_average := fn_student_average(p_student_id);
    IF v_average IS NULL THEN RETURN; END IF;

    -- Convert average score to GPA, round to two places, cap at 4.00.
    p_new_gpa := ROUND(LEAST(v_average / 25, 4), 2);
    IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
        UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || TO_CHAR(p_new_gpa, 'FM990.00'));
    END IF;
END pr_recalculate_gpa;
/

SHOW ERRORS PROCEDURE pr_log_action
SHOW ERRORS PROCEDURE pr_round_score
SHOW ERRORS PROCEDURE pr_enroll_student
SHOW ERRORS PROCEDURE pr_record_score
SHOW ERRORS PROCEDURE pr_recalculate_gpa

PROMPT === Rounding demonstration: 87.3 becomes 87.5 ===
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || TO_CHAR(v_score, 'FM990.0'));
END;
/
