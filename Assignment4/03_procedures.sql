-- ============================================================
-- File    : 03_procedures.sql
-- Phase 2 : Core Procedures
-- Student : Melissa | ID: 28478
-- ============================================================
-- Five procedures that implement the Registrar Module logic.
-- No COMMIT or ROLLBACK inside any procedure (R9).


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : inserts one row into REGISTRAR_LOG
-- Params  : p_action    IN VARCHAR2
--           p_student_id IN NUMBER
--           p_course_id  IN NUMBER   (DEFAULT NULL)
--           p_details    IN VARCHAR2 (DEFAULT NULL)
-- Rules   : R8
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER   DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) AS
BEGIN
    INSERT INTO registrar_log
        (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
        (registrar_log_seq.nextval, p_action, p_student_id,
         p_course_id, p_details, USER, SYSDATE);
END;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : Melissa | ID: 28478
-- ===========================================
-- Multiply by 2, round to whole number, divide by 2.
-- Example: 87.3 -> 174.6 -> 175 -> 87.5
CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
) AS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if all rules pass
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) AS
    v_result     VARCHAR2(50);
    v_stu_name   VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check all enrollment rules
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        -- Insert the new enrollment
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id,
             enrollment_date, status, score, grade)
        VALUES
            (enrollment_seq.nextval, p_student_id, p_course_id,
             SYSDATE, 'Active', NULL, NULL);

        -- Get name and course code for the success message
        v_stu_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id,
            'Enrolled successfully');

        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code;
    ELSE
        -- Rejected - log the reason
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
            v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : records a score for an enrollment after validation
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE
--           p_score          IN NUMBER
--           p_message        OUT VARCHAR2
-- Rules   : R5, R6, R8
-- Author  : Melissa | ID: 28478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) AS
    v_score     NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_grade     VARCHAR2(2);
    v_stu_id    students.student_id%TYPE;
    v_crs_id    courses.course_id%TYPE;
BEGIN
    -- Reject scores outside 0-100 (R5)
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
            'Score ' || p_score || ' for enrollment ' || p_enrollment_id
            || ' out of range (0-100)');
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    -- Round to nearest 0.5 (R5)
    pr_round_score(v_score);

    -- Get old score and student/course for logging
    BEGIN
        SELECT score, student_id, course_id
          INTO v_old_score, v_stu_id, v_crs_id
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL,
                'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected, enrollment not found';
            RETURN;
    END;

    -- Compute letter grade (R6)
    v_grade := fn_letter_grade(v_score);

    -- Update the enrollment
    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    -- Use SQL%ROWCOUNT to confirm the update worked
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', v_stu_id, v_crs_id,
            'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected, enrollment not found';
    ELSE
        pr_log_action('SCORE', v_stu_id, v_crs_id,
            'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL')
            || ', New: ' || v_score || ' (' || v_grade || ')');
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA using rule R7
-- Params  : p_student_id IN students.student_id%TYPE
--           p_old_gpa    OUT NUMBER
--           p_new_gpa    OUT NUMBER
-- Rules   : R7, R8
-- Author  : Melissa | ID: 28478
-- ===========================================
-- GPA = average of graded scores / 25, rounded to 2 dp, max 4.00.
-- If no graded courses, both OUT params return the current GPA
-- and nothing changes.
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) AS
    v_current_gpa students.gpa%TYPE;
    v_avg_score   NUMBER;
    v_new_gpa     NUMBER;
BEGIN
    -- Get current GPA
    SELECT gpa INTO v_current_gpa
      FROM students
     WHERE student_id = p_student_id;

    -- Get average of graded scores (R7)
    v_avg_score := fn_student_average(p_student_id);

    -- If nothing is graded, return current GPA for both
    IF v_avg_score IS NULL THEN
        p_old_gpa := v_current_gpa;
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;

    -- Calculate new GPA (R7): avg / 25, cap at 4.00, round 2 dp
    v_new_gpa := ROUND(LEAST(v_avg_score / 25, 4.00), 2);

    p_old_gpa := v_current_gpa;
    p_new_gpa := v_new_gpa;

    -- Only update and log if the GPA actually changed
    IF v_new_gpa <> NVL(v_current_gpa, 0) THEN
        UPDATE students
           SET gpa = v_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
            'Old GPA: ' || NVL(TO_CHAR(v_current_gpa), 'NULL')
            || ', New GPA: ' || v_new_gpa);
    END IF;
END;
/


-- ===========================================
-- Phase 2 test blocks
-- Student: Melissa | ID: 28478
-- ===========================================

PROMPT === pr_round_score test (87.3 should become 87.5) ===
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/

PROMPT === pr_enroll_student test ===
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === pr_record_score test ===
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === pr_recalculate_gpa test ===
DECLARE
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old || ', New GPA: ' || v_new);
END;
/
