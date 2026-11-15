-- =====================================================================
-- Phase 2: Core Procedures
-- Project : AUCA Registrar Module (Assignment 4)
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- Run order: after 01_setup_and_baseline.sql and 02_functions.sql
-- =====================================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 50


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose  : writes one row to REGISTRAR_LOG
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8, R9 (no COMMIT or ROLLBACK)
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id,
        details, logged_by, logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END pr_log_action;
/

SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5 and returns it in the same parameter
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5, R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student in a course if fn_can_enroll allows it,
--            otherwise logs the rejection
-- Params   : p_student_id IN students.student_id%TYPE
--            p_course_id  IN courses.course_id%TYPE
--            p_message    OUT VARCHAR2
-- Rules    : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_eligibility  VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_eligibility := fn_can_enroll(p_student_id, p_course_id);

    IF v_eligibility = 'OK' THEN

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        v_student_name := fn_student_name(p_student_id);

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_eligibility
        );

        p_message := 'Rejected: ' || v_eligibility;

    END IF;
END pr_enroll_student;
/

SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds and saves a score and its letter grade
-- Params   : p_enrollment_id IN enrollments.enrollment_id%TYPE
--            p_score         IN NUMBER
--            p_message       OUT VARCHAR2
-- Rules    : R5, R6 (through fn_letter_grade), R8, R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score      NUMBER := p_score;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_grade      enrollments.grade%TYPE;
BEGIN
    SELECT MAX(student_id),
           MAX(course_id),
           MAX(score)
    INTO v_student_id,
         v_course_id,
         v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- Rule R5: score must be between 0 and 100.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;
    END IF;

    -- Round the score with the required procedure.
    pr_round_score(v_score);

    -- Convert the score into a letter grade (R6).
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Detect a missing enrollment using SQL%ROWCOUNT.
    IF SQL%ROWCOUNT = 0 THEN

        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: Enrollment not found';

    ELSE

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_score) ||
            ', Grade: ' || v_grade
        );

        p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                     ' (' || v_grade || ')';

    END IF;
END pr_record_score;
/

SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates a student's GPA from graded scores and logs a change
-- Params   : p_student_id IN students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7 (through fn_student_average), R8, R9
-- Author   : Desiree Monconjay Jacobs | ID: 25902
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_new_gpa := p_old_gpa;

    v_average := fn_student_average(p_student_id);

    -- Only recalculate when at least one course is graded.
    IF v_average IS NOT NULL THEN

        p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            pr_log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

        END IF;
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

SHOW ERRORS;


-- =====================================================================
-- TESTS FOR PHASE 2 (everything below is undone by the ROLLBACK at the end)
-- Take one screenshot per test block output.
-- =====================================================================

-- TEST 2.2: pr_round_score (87.3 must become 87.5)
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/

-- TEST 2.1 and 2.3: pr_log_action and pr_enroll_student
-- one enrolled case (1010 in 103) and one rejected case (1001 in 101)
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    pr_log_action('ENROLL', 1001, 101, 'direct test of pr_log_action');

    pr_enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by
FROM registrar_log
ORDER BY log_id;

-- TEST 2.4: pr_record_score
-- a valid score, a score of 105, and an enrollment ID that does not exist
DECLARE
    v_msg    VARCHAR2(200);
    v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT enrollment_id
    INTO v_enr_id
    FROM enrollments
    WHERE student_id = 1010 AND course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(v_enr_id, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

SELECT log_id, action, student_id, course_id, details
FROM registrar_log
WHERE action LIKE 'SCORE%'
ORDER BY log_id;

-- TEST 2.5: pr_recalculate_gpa
-- 1010 changes (a score was just saved), 1001 is then run twice to show a change and then no change
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1010: ' || v_old || ' -> ' || v_new);

    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1001 (first run) : ' || v_old || ' -> ' || v_new);

    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1001 (second run): ' || v_old || ' -> ' || v_new);
END;
/

SELECT log_id, action, student_id, details
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id;

-- Undo every test change (R9: the caller decides)
ROLLBACK;