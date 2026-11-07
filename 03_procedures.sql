-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Loging changes made to the database
-- Params : p_action     IN VARCHAR2,  p_student_id IN NUMBER, p_course_id  IN NUMBER DEFAULT NULL, p_details    IN VARCHAR2 DEFAULT NULL
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
)
IS
BEGIN
    INSERT INTO REGISTRAR_LOG (
        LOG_ID,
        ACTION,
        STUDENT_ID,
        COURSE_ID,
        DETAILS,
        LOGGED_BY,
        LOGGED_AT
    )
    VALUES (
        REGISTRAR_LOG_SEQ.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );

END;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds the value it receives to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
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
-- Purpose : Enrolling the student to a course when they qualify
-- Params : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
)
IS
    v_can_enroll BOOLEAN;
    v_student_name VARCHAR2(200);
    v_course_code  VARCHAR2(30);
    v_reason       VARCHAR2(400);
BEGIN
    -- Check enrollment eligibility
    v_can_enroll := fn_can_enroll(p_student_id, p_course_id);

    IF v_can_enroll THEN

        -- Retrieve student name and course code
        SELECT FIRST_NAME || ' ' || LAST_NAME
        INTO v_student_name
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        SELECT COURSE_CODE
        INTO v_course_code
        FROM COURSES
        WHERE COURSE_ID = p_course_id;

        -- Insert the enrollment
        INSERT INTO ENROLLMENTS (
            ENROLLMENT_ID,
            STUDENT_ID,
            COURSE_ID,
            ENROLLMENT_DATE,
            STATUS,
            SCORE,
            GRADE
        )
        VALUES (
            ENROLLMENT_SEQ.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL,
            NULL
        );

        -- Log successful enrollment
        pr_log_action(
            p_action     => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'Student successfully enrolled'
        );

        -- Return success message
        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        -- Set rejection reason
        v_reason := 'Student does not meet the enrollment requirements.';

        -- Log rejected enrollment
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => v_reason
        );

        -- Return rejection message
        p_message := 'Rejected: ' || v_reason;

    END IF;

END;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : records or changes a student's score for an existing enrollment
-- Params : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
-- Rules : R5
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_old_score    NUMBER;
    v_new_score    NUMBER;
    v_student_id   NUMBER;
    v_course_id    NUMBER;
    v_grade        VARCHAR2(2);
    v_rows_updated NUMBER;
    v_details      VARCHAR2(400);
BEGIN
    -- Retrieve the existing enrollment information
    BEGIN
        SELECT SCORE, STUDENT_ID, COURSE_ID
        INTO v_old_score, v_student_id, v_course_id
        FROM ENROLLMENTS
        WHERE ENROLLMENT_ID = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_details := 'Enrollment ID does not exist: ' ||
                         p_enrollment_id;

            pr_log_action(
                p_action     => 'SCORE_REJECTED',
                p_student_id => NULL,
                p_course_id  => NULL,
                p_details    => v_details
            );

            p_message := 'Rejected: Enrollment ID does not exist.';
            RETURN;
    END;

    -- R5: Validate score
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        v_details := 'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL');

        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => v_details
        );

        p_message := 'Rejected: Score must be between 0 and 100.';
        RETURN;

    END IF;

    -- Round score to nearest 0.5
    v_new_score := p_score;

    pr_round_score(v_new_score);

    -- Calculate letter grade
    v_grade := fn_letter_grade(v_new_score);

    -- Update score and grade
    UPDATE ENROLLMENTS
    SET SCORE = v_new_score,
        GRADE = v_grade
    WHERE ENROLLMENT_ID = p_enrollment_id;

    v_rows_updated := SQL%ROWCOUNT;

    IF v_rows_updated = 0 THEN

        v_details := 'Enrollment no longer exists.';

        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => v_details
        );

        p_message := 'Rejected: Enrollment ID does not exist.';
        RETURN;

    END IF;

    -- Prepare old and new score details
    v_details := 'Old score: ' ||
                 NVL(TO_CHAR(v_old_score), 'NULL') ||
                 ', New score: ' || TO_CHAR(v_new_score);

    -- Log successful score update
    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => v_details
    );

    -- Return success message
    p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                 ' (' || v_grade || ')';

END;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA
-- Params : p_student_id IN NUMBER, p_old_gpa  OUT NUMBER, p_new_gpa OUT NUMBER
-- Rules : R7
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_average NUMBER;
    v_details VARCHAR2(400);
BEGIN
    -- Retrieve the student's current GPA
    SELECT GPA
    INTO p_old_gpa
    FROM STUDENTS
    WHERE STUDENT_ID = p_student_id;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);

    -- Update only when the GPA has changed
    IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN

        UPDATE STUDENTS
        SET GPA = p_new_gpa
        WHERE STUDENT_ID = p_student_id;

        -- Prepare logging details
        v_details := 'Old GPA: ' ||
                     NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                     ', New GPA: ' ||
                     TO_CHAR(p_new_gpa);

        -- Log GPA change
        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_details    => v_details
        );

    END IF;

END;
/