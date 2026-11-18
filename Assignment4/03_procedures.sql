-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG
-- Params : p_action     IN registrar_log.action%TYPE
--          p_student_id IN registrar_log.student_id%TYPE
--          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--          p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules : R8, R9
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
  -- No COMMIT here (R9): the calling program decides.
  INSERT INTO registrar_log (log_id, action, student_id, course_id,
                             details, logged_by, logged_at)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER (the rounded value comes back in
--          the same parameter)
-- Rules : R5
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
  -- Double it, round to a whole number, halve it: 87.3 -> 174.6 -> 175 -> 87.5
  IF p_score IS NOT NULL THEN
    p_score := ROUND(p_score * 2) / 2;
  END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if fn_can_enroll says OK,
--           otherwise rejects the request; both are logged
-- Params : p_student_id IN students.student_id%TYPE
--          p_course_id  IN courses.course_id%TYPE
--          p_message    OUT VARCHAR2
-- Rules : R1, R2, R3, R4, R8, R9
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE,
  p_message    OUT VARCHAR2
) IS
  v_result VARCHAR2(30);
  v_code   courses.course_code%TYPE;
BEGIN
  -- The rules are checked in fn_can_enroll, not repeated here.
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    -- score and grade are left out, so they stay NULL
    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            TRUNC(SYSDATE), 'Active');

    SELECT course_code INTO v_code
    FROM   courses
    WHERE  course_id = p_course_id;

    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    p_message := 'Rejected: ' || v_result;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score with its letter
--           grade, and logs the result
-- Params : p_enrollment_id IN enrollments.enrollment_id%TYPE
--          p_score         IN enrollments.score%TYPE
--          p_message       OUT VARCHAR2
-- Rules : R5, R6, R8, R9
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN enrollments.enrollment_id%TYPE,
  p_score         IN enrollments.score%TYPE,
  p_message       OUT VARCHAR2
) IS
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_score      NUMBER;
  v_grade      VARCHAR2(2);
BEGIN
  -- Fetch the old values for the log. An aggregate always returns one
  -- row (NULLs when the enrollment does not exist), so no exception.
  SELECT MAX(student_id), MAX(course_id), MAX(score)
  INTO   v_student_id, v_course_id, v_old_score
  FROM   enrollments
  WHERE  enrollment_id = p_enrollment_id;

  -- R5: a score must be between 0 and 100
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    p_message := 'Rejected: score must be between 0 and 100';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
  ELSE
    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    -- SQL%ROWCOUNT is 0 when no enrollment has that ID
    IF SQL%ROWCOUNT = 0 THEN
      p_message := 'Rejected: enrollment not found';
      pr_log_action('SCORE_REJECTED', NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found');
    ELSE
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
      pr_log_action('SCORE', v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': ' ||
                    NVL(TO_CHAR(v_old_score), 'none') || ' -> ' || v_score);
    END IF;
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from the graded scores
--           (average / 25, 2 decimals, never above 4.00)
-- Params : p_student_id IN students.student_id%TYPE
--          p_old_gpa    OUT students.gpa%TYPE
--          p_new_gpa    OUT students.gpa%TYPE
-- Rules : R7, R8, R9
-- Author : Kelly TUYISENGE | ID: 28417
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
) IS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
  v_avg NUMBER;
BEGIN
  SELECT gpa INTO v_old
  FROM   students
  WHERE  student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
    -- nothing graded: both OUT values are the current GPA, nothing changes
    v_new := v_old;
  ELSE
    v_new := LEAST(ROUND(v_avg / 25, 2), 4);
    IF v_new <> NVL(v_old, -1) THEN
      UPDATE students
      SET    gpa = v_new
      WHERE  student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'GPA ' || v_old || ' -> ' || v_new);
    END IF;
  END IF;

  p_old_gpa := v_old;
  p_new_gpa := v_new;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- unknown student: nothing to recalculate
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- ===========================================
-- Test 1: pr_round_score, a variable holding 87.3 must contain 87.5
-- ===========================================
SET SERVEROUTPUT ON

DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After: ' || v_score);
END;
/

-- ===========================================
-- Test 2: the other procedures, in one transaction that is undone
-- ===========================================
DECLARE
  v_msg VARCHAR2(200);
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  pr_enroll_student(1010, 103, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg);
  pr_enroll_student(1001, 101, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg);
  pr_record_score(3, 91.2, v_msg);      DBMS_OUTPUT.PUT_LINE(v_msg);
  pr_record_score(5, 105, v_msg);       DBMS_OUTPUT.PUT_LINE(v_msg);
  pr_record_score(9999, 80, v_msg);     DBMS_OUTPUT.PUT_LINE(v_msg);
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('GPA of 1001: ' || v_old || ' -> ' || v_new);
  ROLLBACK;   -- the test leaves no trace in the tables
END;
/