
-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Records an action in REGISTRAR_LOG
-- Params  : p_action IN VARCHAR2
--           p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE DEFAULT NULL
--           p_details IN VARCHAR2 DEFAULT NULL
-- Rules   : R8
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
SET SERVEROUTPUT ON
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
---TESTING---
BEGIN
    pr_log_action(
        p_action     => 'ENROLL',
        p_student_id => 1010,
        p_course_id  => 103,
        p_details    => 'Testing log action procedure'
    );
END;
/
SELECT *
FROM registrar_log
WHERE details = 'Testing log action procedure';

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : Updated value through p_score
-- Rules   : R5
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/
---TESTING----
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
-- Params  : p_student_id IN
--           p_course_id IN
--           p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(50);
    v_student_name VARCHAR2(200);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            grade,
            score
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
            v_result
        );

        p_message := 'Rejected: ' || v_result;

    END IF;
END;
/
---TESTING---
DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records and updates a student's score
-- Params  : p_enrollment_id IN
--           p_score IN NUMBER
--           p_message OUT VARCHAR2
-- Rules   : R5, R6, R8
-- Author  : Keza NTIRIVAMUNDA  | ID: 28953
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
    v_grade VARCHAR2(2);
BEGIN
    -- Check score range and retrieve enrollment details
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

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

        p_message := 'Rejected: invalid score';
        RETURN;
    END IF;

    -- Get old score and student details
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_student_id := NULL;
            v_course_id := NULL;
            v_old_score := NULL;
    END;

    -- Round score
    v_new_score := p_score;
    pr_round_score(v_new_score);

    -- Get letter grade
    v_grade := fn_letter_grade(v_new_score);

    -- Update enrollment
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Check whether an enrollment was updated
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: enrollment not found';
        RETURN;
    END IF;

    -- Log successful score change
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
---TESTING---
SELECT enrollment_id, student_id, course_id, score, grade
FROM enrollments
WHERE student_id = 1010;


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA
-- Params  : p_student_id IN
--           p_old_gpa OUT NUMBER
--           p_new_gpa OUT NUMBER
-- Rules   : R7, R8
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT NUMBER,
    p_new_gpa OUT NUMBER
)
IS
    v_average NUMBER;
BEGIN

    -- Get current GPA
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Initially preserve current GPA
    p_new_gpa := p_old_gpa;

    -- Calculate average of graded scores
    v_average := fn_student_average(p_student_id);

    -- Do not update GPA if no graded course exists
    IF v_average IS NULL THEN
        RETURN;
    END IF;

    -- Calculate new GPA
    p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);

    -- Update only if GPA has changed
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

END;
/
---TESTING---
DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/




