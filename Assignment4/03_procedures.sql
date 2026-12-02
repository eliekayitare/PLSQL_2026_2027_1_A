
-- =========================================================
-- Assignment 4: AUCA Registrar Module
-- File: 03_procedures.sql
-- Phase 2: Core Procedures
-- =========================================================


-- =========================================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts an action into REGISTRAR_LOG.
-- Params  : p_action IN, p_student_id IN,
--           p_course_id IN DEFAULT NULL,
--           p_details IN DEFAULT NULL
-- Rules   : R8
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        UPPER(p_action),
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END pr_log_action;
/

-- =========================================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5.
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- =========================================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student if enrollment rules allow it.
-- Params  : p_student_id IN,
--           p_course_id IN,
--           p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8, R9
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check          VARCHAR2(200);
    v_reason         VARCHAR2(100);
    v_student_name   VARCHAR2(200);
    v_course_code    courses.course_code%TYPE;
    v_enrollment_id  enrollments.enrollment_id%TYPE;
BEGIN
    -- Check enrollment eligibility using the required function.
    v_check := fn_can_enroll(p_student_id, p_course_id);

    -- Accept OK (assignment specification) and YES
    -- (the currently compiled version of your function).
    IF v_check NOT IN ('OK', 'YES') THEN

        -- Convert current function messages to assignment reasons.
        IF v_check = 'Student not found' THEN
            v_reason := 'STUDENT NOT FOUND';
        ELSIF v_check = 'Student is not active' THEN
            v_reason := 'STUDENT NOT ACTIVE';
        ELSIF v_check = 'Course not found' THEN
            v_reason := 'COURSE NOT FOUND';
        ELSIF v_check = 'Already enrolled in this course' THEN
            v_reason := 'ALREADY ENROLLED';
        ELSIF v_check = 'Course is full' THEN
            v_reason := 'COURSE FULL';
        ELSIF v_check = 'GPA requirement not met for 500-level course' THEN
            v_reason := 'GPA TOO LOW';
        ELSE
            v_reason := v_check;
        END IF;

        p_message := 'Rejected: ' || v_reason;

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_reason
        );

        RETURN;
    END IF;

    -- Get student name and course code for the success message.
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    -- Use the enrollment sequence required by the assignment.
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        enrollment_date,
        status
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        p_student_id,
        p_course_id,
        SYSDATE,
        'Active'
    )
    RETURNING enrollment_id INTO v_enrollment_id;

    p_message := 'Enrolled: ' || v_student_name
                 || ' in ' || v_course_code;

    pr_log_action(
        'ENROLL',
        p_student_id,
        p_course_id,
        p_message
    );

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        p_message := 'Rejected: ALREADY ENROLLED';

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            'ALREADY ENROLLED'
        );

    WHEN OTHERS THEN
        p_message := 'Rejected: ' || SQLERRM;

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            SQLERRM
        );
END pr_enroll_student;
/

-- =========================================================
-- PROCEDURE: pr_record_score
-- Purpose : Validates and records a score and letter grade.
-- Params  : p_enrollment_id IN,
--           p_score IN,
--           p_message OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  NUMBER;
    v_grade      enrollments.grade%TYPE;
BEGIN
    -- Find the enrollment and its previous score.
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: enrollment not found';

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment ID ' || p_enrollment_id || ' not found'
            );

            RETURN;
    END;

    -- Reject scores outside the allowed range.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected: score must be between 0 and 100';

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Rejected score: ' || NVL(TO_CHAR(p_score), 'NULL')
        );

        RETURN;
    END IF;

    -- Round score using the required procedure.
    v_new_score := p_score;
    pr_round_score(v_new_score);

    -- Get letter grade using the required function.
    v_grade := fn_letter_grade(v_new_score);

    -- Update score and grade.
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Detect an enrollment ID that no longer exists.
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected: enrollment not found';

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ID not found during update'
        );

        RETURN;
    END IF;

    p_message := 'Score saved: ' || TO_CHAR(v_new_score)
                 || ' (' || v_grade || ')';

    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL')
        || '; New score: ' || TO_CHAR(v_new_score)
        || '; Grade: ' || v_grade
    );

EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Rejected: ' || SQLERRM;

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            SQLERRM
        );
END pr_record_score;
/

-- =========================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates GPA from the student's graded scores.
-- Params  : p_student_id IN,
--           p_old_gpa OUT,
--           p_new_gpa OUT
-- Rules   : R7, R8, R9
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    -- Read the current GPA.
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Use the required helper function.
    v_average := fn_student_average(p_student_id);

    -- If the student has no graded courses, do not change GPA.
    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    -- GPA = average score / 25, rounded to 2 decimals,
    -- and never above 4.00.
    p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);

    -- Update and log only when GPA changes.
    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL')
            || '; New GPA: ' || TO_CHAR(p_new_gpa)
        );
    END IF;
END pr_recalculate_gpa;
/
