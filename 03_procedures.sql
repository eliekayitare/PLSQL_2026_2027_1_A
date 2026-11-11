--Phase 2: Core procedures


--================================================
--PROCEDURE: pr_log_action
--Purpose  : Autonomously records auditing actions into REGISTRAR_LOG
--Params   : p_action     IN VARCHAR2
--           p_student_id IN NUMBER
--           p_course_id  IN NUMBER
--           p_details    IN VARCHAR2
--Rules    : Autonomous logging (Rule R9 compliant)
--Author   : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_details    IN VARCHAR2
)
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    ) VALUES (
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



--================================================
--PROCEDURE: pr_round_score
--Purpose  : Rounds a score to the nearest 0.5 in place
--Params   : p_score IN OUT NUMBER
--Rules    : R5, R9
--Author   : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Test block

SET SERVEROUTPUT ON;

DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before call: ' || v_test_score);
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('After call : ' || v_test_score);
END;
/



--================================================
--PROCEDURE: pr_enroll_student
--Purpose  : Enrolls a student in a course if eligible, or logs rejection
--Params   : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--Rules    : R1, R2, R3, R4, R8, R9
--Author   : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check        VARCHAR2(50);
    v_student_name VARCHAR2(150);
    v_course_code  courses.course_code%TYPE;
BEGIN
    --  Check eligibility using helper function
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        -- Insert new active enrollment record
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score
        ) VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL
        );

        -- Retrieve names for message and logging
        v_student_name := fn_student_name(p_student_id);
        
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Format success message
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;

        -- Rule R8: Log enrollment action
        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        -- Format rejection message
        p_message := 'Rejected: ' || v_check;

        -- Rule R8: Log rejection action with failure reason
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
    END IF;
END pr_enroll_student;
/



--================================================
--PROCEDURE: pr_record_score
--Purpose  : Validates, rounds, and records a course score and letter grade
--Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  NUMBER
--           p_message       OUT VARCHAR2
--Rules    : R5, R6, R8, R9
--Author   : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_rounded_score NUMBER := p_score;
    v_grade         VARCHAR2(2);
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_old_score     enrollments.score%TYPE;
BEGIN
    --Check score range (Rule R5: 0 to 100)
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged';
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Score must be between 0 and 100. Attempted: ' || p_score
        );
        RETURN;
    END IF;

    -- Check if enrollment exists and get student_id, course_id, and current score
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected, enrollment not found';
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment ID not found: ' || p_enrollment_id
            );
            RETURN;
    END;

    --  Round score to nearest 0.5 (Rule R5)
    pr_round_score(v_rounded_score);

    --  Derive letter grade (Rule R6)
    v_grade := fn_letter_grade(v_rounded_score);

    -- 5. Update score and grade in enrollments
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Use SQL%ROWCOUNT verification
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ID not found: ' || p_enrollment_id
        );
        RETURN;
    END IF;

    --  Log successful score recording (Rule R8)
    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New score: ' || v_rounded_score
    );

    -- Format success message
    p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
END pr_record_score;
/


--================================================
--PROCEDURE: pr_recalculate_gpa
--Purpose  : Recalculates a student's GPA based on Rule R7 and updates records
--Params   : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
--Rules    : R7, R8, R9
--Author   : Eric Kayihura  ID: 29719
--================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_avg           NUMBER;
    v_calculated_gpa students.gpa%TYPE;
BEGIN
    -- 1. Get student's current stored GPA
    SELECT NVL(gpa, 0)
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- 2. Calculate average of graded scores using helper function
    v_avg := fn_student_average(p_student_id);

    -- 3. If no graded courses exist, make no changes
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    -- 4. Apply Rule R7 formula: GPA = AVG / 25, capped at 4.00, rounded to 2 decimals
    v_calculated_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);
    p_new_gpa := v_calculated_gpa;

    -- 5. Update table and log if GPA changed
    IF p_old_gpa != p_new_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        -- Rule R8: Log GPA update
        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || TO_CHAR(p_old_gpa, '0.00') || ', New GPA: ' || TO_CHAR(p_new_gpa, '0.00')
        );
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

