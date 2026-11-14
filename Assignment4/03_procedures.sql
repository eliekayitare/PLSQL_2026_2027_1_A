-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 4 - Phase 2: Core Procedures
-- File: 03_procedures.sql
-- Student: Mutangana Benoni | ID: 20252SEN412

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts one registrar audit-log row.
-- Params  : p_action IN registrar_log.action%TYPE,
--           p_student_id IN registrar_log.student_id%TYPE,
--           p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
--           p_details IN registrar_log.details%TYPE DEFAULT NULL
-- Returns : None
-- 
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id, details,
        logged_by, logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL, p_action, p_student_id,
        p_course_id, p_details, USER, SYSDATE
    );
END;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5.
-- Params  : p_score IN OUT NUMBER
-- Returns : None; rounded value is returned through p_score.
-- Rules   : R5, R9
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls an eligible student or records the rejection.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE,
--           p_message OUT VARCHAR2
-- Returns : None; result message is returned through p_message.
-- Rules   : R1, R2, R3, R4, R8, R9
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check_result VARCHAR2(50);
    v_student_name VARCHAR2(200);
BEGIN
    v_check_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_check_result = 'OK' THEN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, enrollment_date,
            status, score, grade
        )
        VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            SYSDATE, 'Active', NULL, NULL
        );

        v_student_name := fn_student_name(p_student_id);

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || TO_CHAR(p_course_id);
    ELSE
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_check_result
        );

        p_message := 'Rejected: ' || v_check_result;
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Validates, rounds and saves an enrollment score and grade.
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--           p_score IN NUMBER,
--           p_message OUT VARCHAR2
-- Returns : None; result message is returned through p_message.
-- Rules   : R5, R6, R8, R9
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score enrollments.score%TYPE;
    v_old_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id
              INTO v_student_id, v_course_id
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_student_id := NULL;
                v_course_id := NULL;
        END;

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score ' || TO_CHAR(p_score) ||
            ' for enrollment ' || TO_CHAR(p_enrollment_id)
        );

        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    -- Aggregate SELECT returns one row even when the enrollment
    -- does not exist; UPDATE and SQL%ROWCOUNT make the final check.
    SELECT MAX(score), MAX(student_id), MAX(course_id)
      INTO v_old_score, v_student_id, v_course_id
      FROM enrollments
     WHERE enrollment_id = p_enrollment_id;

    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || TO_CHAR(p_enrollment_id)
        );
        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Enrollment ' || TO_CHAR(p_enrollment_id) ||
            ': old score=' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', new score=' || TO_CHAR(v_score)
        );

        p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                     ' (' || v_grade || ')';
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and saves one student's GPA.
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_old_gpa OUT students.gpa%TYPE,
--           p_new_gpa OUT students.gpa%TYPE
-- Returns : None; old and new GPA are returned through OUT parameters.
-- Rules   : R7, R8, R9
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_current_gpa students.gpa%TYPE;
    v_average_score NUMBER;
BEGIN
    SELECT gpa
      INTO v_current_gpa
      FROM students
     WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;
    p_new_gpa := v_current_gpa;

    v_average_score := fn_student_average(p_student_id);

    -- No graded courses: keep the current GPA unchanged.
    IF v_average_score IS NULL THEN
        RETURN;
    END IF;

    -- R7: average graded score divided by 25, rounded to 2 decimals,
    -- with a maximum GPA of 4.00.
    p_new_gpa := LEAST(4, ROUND(v_average_score / 25, 2));

    IF p_new_gpa <> v_current_gpa THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA=' || TO_CHAR(v_current_gpa) ||
            ', new GPA=' || TO_CHAR(p_new_gpa)
        );
    END IF;
END;
/

-- ============================================================
-- TEST 1: pr_round_score must change 87.3 to 87.5.
-- ============================================================
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || TO_CHAR(v_test_score));
END;
/

-- ============================================================
-- TEST 2: Display validity of the Phase 2 procedures.
-- ============================================================
SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
  AND object_name IN (
      'PR_LOG_ACTION',
      'PR_ROUND_SCORE',
      'PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE',
      'PR_RECALCULATE_GPA'
  )
ORDER BY object_name;

-- IMPORTANT:
-- Do not add COMMIT or ROLLBACK inside these procedures.
-- The calling script controls the transaction.
