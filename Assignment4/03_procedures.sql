-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 2: CORE PROCEDURES
-- Schema: ALAA
-- Author: [Alaa Balhusn] | ID: [28530]
-- ============================================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Records an action in REGISTRAR_LOG
-- Params  : p_action IN VARCHAR2
--           p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE DEFAULT NULL
--           p_details IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R8
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN VARCHAR2,
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE DEFAULT NULL,
    p_details IN VARCHAR2 DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
END;
/
-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : None (modified through IN OUT parameter)
-- Rules   : R5
-- Author  : Alaa Balhusn | ID: [28530]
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
-- TEST: pr_round_score
-- Purpose: Verify rounding to the nearest 0.5
-- Expected result: 87.3 becomes 87.5
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_score);

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_score);
END;
/
-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
--           p_message OUT VARCHAR2
-- Returns : None (message returned through OUT parameter)
-- Rules   : R1, R2, R3, R4, R8
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score,
            grade
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL,
            NULL
        );

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;

    END IF;
END;
/
-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records a score and calculates its letter grade
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE
--           p_score IN NUMBER
--           p_message OUT VARCHAR2
-- Returns : None (message returned through OUT parameter)
-- Rules   : R5, R6, R8
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_old_score enrollments.score%TYPE;
    v_new_score NUMBER;
    v_grade enrollments.grade%TYPE;
BEGIN

    -- Check score range
    IF p_score < 0 OR p_score > 100 OR p_score IS NULL THEN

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
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;
    END IF;


    -- Get enrollment information
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;


    -- Round score
    v_new_score := p_score;

    pr_round_score(v_new_score);


    -- Calculate letter grade
    v_grade := fn_letter_grade(v_new_score);


    -- Update enrollment
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;


    -- Log score change
    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
        ', New score: ' || TO_CHAR(v_new_score)
    );


    p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                 ' (' || v_grade || ')';

END;
/
-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA
-- Params  : p_student_id IN students.student_id%TYPE
--           p_old_gpa OUT students.gpa%TYPE
--           p_new_gpa OUT students.gpa%TYPE
-- Returns : None (values returned through OUT parameters)
-- Rules   : R7, R8
-- Author  : Alaa Balhusn | ID: [28530]
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN

    -- Get current GPA
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Initially, new GPA equals old GPA
    p_new_gpa := p_old_gpa;

    -- Get average of graded scores
    v_average := fn_student_average(p_student_id);

    -- Recalculate only if graded courses exist
    IF v_average IS NOT NULL THEN

        p_new_gpa := LEAST(
            ROUND(v_average / 25, 2),
            4.00
        );

        -- Update only if GPA changes
        IF p_new_gpa <> p_old_gpa OR p_old_gpa IS NULL THEN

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

END;
/
-- ============================================================
-- END OF PHASE 2
-- ============================================================