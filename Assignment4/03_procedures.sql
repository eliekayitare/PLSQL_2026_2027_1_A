-- ===========================================
-- PHASE 2: Core procedures
-- No COMMIT and no ROLLBACK inside any procedure (R9).
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params : p_action     IN registrar_log.action%TYPE,
--          p_student_id IN registrar_log.student_id%TYPE,
--          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
--          p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules : R8, R9 (no COMMIT)
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL)
IS
BEGIN
  -- logged_by (USER) and logged_at (SYSDATE) come from the column defaults
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and returns it in the same parameter
-- Params : p_score IN OUT NUMBER
-- Rules : R5
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER)
IS
BEGIN
  p_score := ROUND(p_score * 2) / 2;   -- 87.3*2 = 174.6 -> 175 -> 87.5
END pr_round_score;
/

-- Test for 2.2: 87.3 must become 87.5
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After call: ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student if fn_can_enroll says 'OK', otherwise logs the rejection
-- Params : p_student_id IN students.student_id%TYPE,
--          p_course_id  IN courses.course_id%TYPE,
--          p_message    OUT VARCHAR2
-- Rules : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2)
IS
  v_result VARCHAR2(30);
  v_code   courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            TRUNC(SYSDATE), 'Active');

    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  ELSE
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
    p_message := 'Rejected: ' || v_result;
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--          p_score         IN enrollments.score%TYPE,
--          p_message       OUT VARCHAR2
-- Rules : R5, R6, R8, R9
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2)
IS
  v_student enrollments.student_id%TYPE;
  v_course  enrollments.course_id%TYPE;
  v_old     enrollments.score%TYPE;
  v_score   enrollments.score%TYPE;
  v_grade   enrollments.grade%TYPE;
BEGIN
  -- read the old values for the log (they stay NULL if the enrollment does not exist)
  BEGIN
    SELECT student_id, course_id, score
    INTO   v_student, v_course, v_old
    FROM   enrollments WHERE enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL;
  END;

  -- R5: the score must be between 0 and 100
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    pr_log_action('SCORE_REJECTED', v_student, v_course,
                  'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
    p_message := 'Rejected: score must be between 0 and 100, score unchanged';
  ELSE
    v_score := p_score;
    pr_round_score(v_score);              -- IN OUT parameter needs a variable
    v_grade := fn_letter_grade(v_score);  -- R6

    UPDATE enrollments
    SET    score = v_score, grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    -- SQL%ROWCOUNT must be checked immediately after the UPDATE
    IF SQL%ROWCOUNT = 0 THEN
      pr_log_action('SCORE_REJECTED', NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found');
      p_message := 'Rejected: enrollment not found';
    ELSE
      pr_log_action('SCORE', v_student, v_course,
                    'Enrollment ' || p_enrollment_id || ': ' ||
                    NVL(TO_CHAR(v_old), 'NULL') || ' -> ' || v_score);
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from graded scores; updates and logs if it changed
-- Params : p_student_id IN students.student_id%TYPE,
--          p_old_gpa    OUT students.gpa%TYPE,
--          p_new_gpa    OUT students.gpa%TYPE
-- Rules : R7, R8, R9
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE)
IS
  v_avg NUMBER;
  v_new students.gpa%TYPE;
BEGIN
  SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
    p_new_gpa := p_old_gpa;                      -- nothing graded: no change
  ELSE
    v_new := LEAST(ROUND(v_avg / 25, 2), 4.00);  -- R7: never above 4.00
    IF p_old_gpa IS NULL OR v_new <> p_old_gpa THEN
      UPDATE students SET gpa = v_new WHERE student_id = p_student_id;
      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || v_new);
    END IF;
    p_new_gpa := v_new;
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

SHOW ERRORS
