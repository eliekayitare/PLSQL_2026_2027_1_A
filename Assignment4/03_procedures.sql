
-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Records an action in REGISTRAR_LOG
-- Params  :
--   p_action     IN
--   p_student_id IN
--   p_course_id  IN DEFAULT NULL
--   p_details    IN DEFAULT NULL
-- Rules   : R8
-- Author  : Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE DEFAULT NULL,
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
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END;
/
BEGIN
    pr_log_action(
        'ENROLL',
        1010,
        103,
        'Testing the logging procedure'
    );
END;
/
SELECT *
FROM registrar_log
ORDER BY log_id DESC;



-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  :  Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/


SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student in a course
-- Params  :
--   p_student_id IN
--   p_course_id  IN
--   p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8, R9
-- Author  :  Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result      VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check if the student can enroll
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- Get student name and course code
        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Insert the enrollment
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

        -- Record successful enrollment
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' ||
                     v_student_name || ' in ' || v_course_code;

    ELSE

        -- Record rejected enrollment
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

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records and validates a student's score
-- Params  :
--   p_enrollment_id IN
--   p_score         IN
--   p_message       OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- Author  :  Elaf Omer | ID: 20251SEN471
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    v_score     enrollments.score%TYPE;
    v_old_score enrollments.score%TYPE;
    v_grade     enrollments.grade%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    -- Reject scores outside 0 to 100
    IF p_score < 0 OR p_score > 100 OR p_score IS NULL THEN

        -- Get student and course IDs for logging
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

        p_message := 'Rejected: score must be between 0 and 100';

    ELSE
        -- Round the score
        v_score := p_score;
        pr_round_score(v_score);

        -- Get old score and student/course IDs
        BEGIN
            SELECT score, student_id, course_id
            INTO v_old_score, v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_old_score := NULL;
                v_student_id := NULL;
                v_course_id := NULL;
        END;

        -- Update score and grade
        UPDATE enrollments
        SET score = v_score,
            grade = fn_letter_grade(v_score)
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: enrollment not found';

        ELSE
            v_grade := fn_letter_grade(v_score);

            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || TO_CHAR(v_score)
            );

            p_message := 'Score saved: ' ||
                         TO_CHAR(v_score) || ' (' || v_grade || ')';
        END IF;
    END IF;
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(3, 91.2, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

