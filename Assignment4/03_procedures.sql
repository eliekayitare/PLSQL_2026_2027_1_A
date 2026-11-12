-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose  : Records Registrar activities
-- Params   : p_action IN
--            p_student_id IN
--            p_course_id IN DEFAULT NULL
--            p_details IN DEFAULT NULL
-- Returns  : None
-- Rules    : R8
-- Author   : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN REGISTRAR_LOG.ACTION%TYPE,
    p_student_id IN REGISTRAR_LOG.STUDENT_ID%TYPE,
    p_course_id IN REGISTRAR_LOG.COURSE_ID%TYPE DEFAULT NULL,
    p_details IN REGISTRAR_LOG.DETAILS%TYPE DEFAULT NULL)
IS
BEGIN
    INSERT INTO REGISTRAR_LOG (LOG_ID, ACTION, STUDENT_ID, COURSE_ID, DETAILS)
    VALUES (REGISTRAR_LOG_SEQ.NEXTVAL, p_action,  p_student_id, p_course_id,p_details);
END pr_log_action;
/

-- Then lets test procedure 1
BEGIN
    pr_log_action( p_action => 'ENROLL', p_student_id => 1010, p_course_id => 103, p_details => 'Testing Registrar log procedure');
END;
/
 -- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose  : Rounds a score to the nearest 0.5
-- Params   : p_score IN OUT NUMBER
-- Returns  : Rounded score through IN OUT parameter
-- Rules    : R5
-- Author   : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
---TESTING PROCEDURE 2
SET SERVEROUTPUT ON;
DECLARE
    v_score NUMBER := 87.3;
BEGIN
'Before rounding: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE(  'After rounding: ' || v_score  );
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : Enrolls an eligible student in a course
-- Params   : p_student_id IN
--            p_course_id IN
--            p_message OUT VARCHAR2
-- Returns  : Enrollment result through p_message
-- Rules    : R1, R2, R3, R4, R8
-- Author   : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (p_student_id IN STUDENTS.STUDENT_ID%TYPE, p_course_id IN COURSES.COURSE_ID%TYPE, p_message OUT VARCHAR2)
IS
    v_result VARCHAR2(50);
    v_student_name VARCHAR2(200);
    v_course_code COURSES.COURSE_CODE%TYPE;
BEGIN
    -- Check whether enrollment is allowed
    v_result := fn_can_enroll(  p_student_id,  p_course_id  );
    IF v_result = 'OK' THEN
        -- Retrieve student name
        v_student_name := fn_student_name(p_student_id);
        -- Retrieve course code
        SELECT COURSE_CODE  INTO v_course_code
        FROM COURSES  WHERE COURSE_ID = p_course_id;
        -- Insert the enrollment
        INSERT INTO ENROLLMENTS (ENROLLMENT_ID, STUDENT_ID, COURSE_ID, STATUS,GRADE,SCORE)
        VALUES (ENROLLMENT_SEQ.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active',NULL,NULL);
        -- Record successful enrollment
        pr_log_action('ENROLL', p_student_id,   p_course_id, 'Student enrolled successfully');
        -- Return success message
        p_message := 'Enrolled: ' ||v_student_name ||' in ' ||v_course_code;
    ELSE
        -- Record rejected enrollment
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        -- Return rejection message
        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/

--TEST FOR PROCEDURE 3
SET SERVEROUTPUT ON;
DECLARE
    v_message VARCHAR2(200);
BEGIN 
pr_enroll_student(p_student_id => 1021,p_course_id => 103,p_message => v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
--TEST ALSO FOR REJECTION
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(p_student_id => 9999,p_course_id => 101,p_message => v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : Records and grades an enrollment score
-- Params   : p_enrollment_id IN
--            p_score IN
--            p_message OUT VARCHAR2
-- Returns  : Result through p_message
-- Rules    : R5, R6, R8
-- Author   : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (  p_enrollment_id IN ENROLLMENTS.ENROLLMENT_ID%TYPE, p_score IN NUMBER,  p_message OUT VARCHAR2)
IS
    v_new_score NUMBER;
    v_old_score ENROLLMENTS.SCORE%TYPE;
    v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
    v_course_id ENROLLMENTS.COURSE_ID%TYPE;
    v_grade VARCHAR2(2);
BEGIN

    -- Reject scores outside 0 to 100
  IF p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT STUDENT_ID, COURSE_ID
            INTO v_student_id, v_course_id
                 WHERE ENROLLMENT_ID = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_student_id := NULL; v_course_id := NULL;
        END;
        pr_log_action(  'SCORE_REJECTED',v_student_id, v_course_id, 'Invalid score: ' || p_score);
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;
    -- Retrieve old score and enrollment details
    BEGIN
        SELECT SCORE, STUDENT_ID, COURSE_ID
        INTO v_old_score, v_student_id, v_course_id
        FROM ENROLLMENTS
        WHERE ENROLLMENT_ID = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id);
            p_message := 'Rejected: enrollment not found';
            RETURN;
    END;
    -- Copy input score into a variable
v_new_score := p_score; 
    -- Round score using existing procedure
    pr_round_score(v_new_score);
    -- Calculate letter grade using existing function
    v_grade := fn_letter_grade(v_new_score);
-- Update score and grade
    UPDATE ENROLLMENTS
    SET SCORE = v_new_score,  GRADE = v_grade
    WHERE ENROLLMENT_ID = p_enrollment_id;
    -- Check whether an enrollment was updated
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED',v_student_id, v_course_id,  'Enrollment not found');
        p_message := 'Rejected: enrollment not found'; 
    ELSE
        -- Record successful score change
        pr_log_action('SCORE',v_student_id, v_course_id,
'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New score: ' || TO_CHAR(v_new_score)  );
    p_message := 'Score saved: ' ||  TO_CHAR(v_new_score) ||' (' || v_grade || ')'; 
    END IF;
END pr_record_score;
/
-- TEST FOR PROCEDURE 4
-- TEST1 FOR VALID SCORE
SET SERVEROUTPUT ON;
DECLARE 
 v_message VARCHAR2(200);
BEGIN
    pr_record_score( p_enrollment_id => 33,p_score => 91.2, p_message => v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
--TEST2 FOR INVALID SCORE
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(p_enrollment_id => 5,p_score => 105, p_message => v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : Recalculates and updates student GPA
-- Params   : p_student_id IN
--            p_old_gpa OUT
--            p_new_gpa OUT
-- Returns  : Old and new GPA through OUT parameters
-- Rules    : R7, R8
-- Author   : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN STUDENTS.STUDENT_ID%TYPE,
    p_old_gpa OUT STUDENTS.GPA%TYPE,
    p_new_gpa OUT STUDENTS.GPA%TYPE
)
IS
    v_average NUMBER;
    v_current_gpa STUDENTS.GPA%TYPE;

BEGIN

    -- Retrieve current GPA

    SELECT GPA
    INTO v_current_gpa
    FROM STUDENTS
    WHERE STUDENT_ID = p_student_id;


    -- Assign old GPA

    p_old_gpa := v_current_gpa;


    -- Calculate average using existing function

    v_average := fn_student_average(p_student_id);


    -- If student has no graded course, do not update

    IF v_average IS NULL THEN

        p_new_gpa := v_current_gpa;

        RETURN;

    END IF;


    -- Calculate new GPA

    p_new_gpa := LEAST(
        4.00,
        ROUND(v_average / 25, 2)
    );


    -- Update only when GPA changes

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

        UPDATE STUDENTS
        SET GPA = p_new_gpa
        WHERE STUDENT_ID = p_student_id;


        -- Log GPA change

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

    END IF;

END pr_recalculate_gpa;
/

-- TEST FOR PROCEDURE 5 using student_id (1021)
SET SERVEROUTPUT ON;
DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    PR_RECALCULATE_GPA(p_student_id => 1021,p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student ID: 1021');
    DBMS_OUTPUT.PUT_LINE(  'Old GPA: ' || NVL(TO_CHAR(v_old_gpa), 'NULL') );
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || NVL(TO_CHAR(v_new_gpa), 'NULL')  );
END;
/
 -- verify the updated GPA in the students table
SELECT student_id, gpa FROM students WHERE student_id = 1021;
