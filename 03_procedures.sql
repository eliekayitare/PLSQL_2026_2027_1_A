
SET SERVEROUTPUT ON
 
-- ---------------------------------------------------------------------
-- 2.1 pr_log_action (R8)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER   DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id,
                               details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            p_details, USER, SYSDATE);
END pr_log_action;
/
 
-- ---------------------------------------------------------------------
-- 2.2 pr_round_score (R5)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/
 
-- Test: 87.3 must become 87.5
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/
 
-- ---------------------------------------------------------------------
-- 2.3 pr_enroll_student
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  NUMBER,
    p_course_id  IN  NUMBER,
    p_message    OUT VARCHAR2
) IS
    v_check        VARCHAR2(500);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
 
    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                 enrollment_date, status, grade, score)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                TRUNC(SYSDATE), 'Active', NULL, NULL);
 
        SELECT first_name || ' ' || last_name
          INTO v_student_name
          FROM students
         WHERE student_id = p_student_id;
 
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
 
        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/
 
-- ---------------------------------------------------------------------
-- 2.4 pr_record_score (R5)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  NUMBER,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score      NUMBER := p_score;
    v_grade      VARCHAR2(2);
    v_old_score  NUMBER;
    v_student_id NUMBER;
    v_course_id  NUMBER;
BEGIN
    -- MAX() returns NULLs (not NO_DATA_FOUND) when the ID does not exist
    SELECT MAX(student_id), MAX(course_id), MAX(score)
      INTO v_student_id, v_course_id, v_old_score
      FROM enrollments
     WHERE enrollment_id = p_enrollment_id;
 
    -- R5: valid range is 0 to 100
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id ||
                      ': invalid score ' || NVL(TO_CHAR(p_score), 'NULL'));
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;
 
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);
 
    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;
 
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ID ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id ||
                      ': old=' || NVL(TO_CHAR(v_old_score), 'none') ||
                      ', new=' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/
 
-- ---------------------------------------------------------------------
-- 2.5 pr_recalculate_gpa (R7)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_avg NUMBER;
BEGIN
    SELECT gpa
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;
 
    v_avg := fn_student_average(p_student_id);
 
    -- No graded course: return current GPA, change nothing
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;
 
    p_new_gpa := ROUND(v_avg / 25, 2);   -- R7: REPLACE with your rule
 
    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;
 
        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'old=' || NVL(TO_CHAR(p_old_gpa), 'none') ||
                      ', new=' || p_new_gpa);
    END IF;
END pr_recalculate_gpa;
/
 
-- =====================================================================
-- TESTS (everything is rolled back at the end)
-- =====================================================================
DECLARE
    v_msg  VARCHAR2(500);
    v_old  NUMBER;
    v_new  NUMBER;
BEGIN
    -- 2.3 enroll: one attempt (result depends on fn_can_enroll rules)
    pr_enroll_student(1001, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll 1       : ' || v_msg);
    pr_enroll_student(1001, 101, v_msg);   -- already enrolled -> expect rejection
    DBMS_OUTPUT.PUT_LINE('Enroll 2       : ' || v_msg);
 
    -- 2.4 record score
    pr_record_score(98, 87.3, v_msg);      -- valid, ID 98 has no score yet
    DBMS_OUTPUT.PUT_LINE('Score valid    : ' || v_msg);
    pr_record_score(98, 105, v_msg);       -- out of range
    DBMS_OUTPUT.PUT_LINE('Score invalid  : ' || v_msg);
    pr_record_score(99999, 80, v_msg);     -- nonexistent enrollment
    DBMS_OUTPUT.PUT_LINE('Score no ID    : ' || v_msg);
 
    -- 2.5 GPA
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1001       : old=' || v_old || ' new=' || v_new);
 
    ROLLBACK;
END;
/