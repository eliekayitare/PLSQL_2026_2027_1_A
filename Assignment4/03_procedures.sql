-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose  : writes one row to REGISTRAR_LOG
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8, R9 (no COMMIT/ROLLBACK)
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
  -- logged_by (USER) and logged_at (SYSDATE) come from the column defaults
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
  IF p_score IS NOT NULL THEN
    p_score := ROUND(p_score * 2) / 2;
  END IF;
END pr_round_score;
/

-- Required short test block: 87.3 -> 87.5
SET SERVEROUTPUT ON
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After call: ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student if fn_can_enroll says OK, else logs rejection
-- Params   : p_student_id IN students.student_id%TYPE
--            p_course_id  IN courses.course_id%TYPE
--            p_message    OUT VARCHAR2
-- Rules    : R1, R2, R3, R4 (via fn_can_enroll), R8, R9
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
) IS
  v_result VARCHAR2(100);
  v_code   courses.course_code%TYPE;
  v_text   VARCHAR2(400);
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    SELECT course_code INTO v_code
    FROM   courses WHERE course_id = p_course_id;

    INSERT INTO enrollments
      (enrollment_id, student_id, course_id, enrollment_date, status, score, grade)
    VALUES
      (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active', NULL, NULL);

    v_text := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, v_text);
    p_message := v_text;
  ELSE
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
    p_message := 'Rejected: ' || v_result;
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds and saves a score and its letter grade
-- Params   : p_enrollment_id IN enrollments.enrollment_id%TYPE
--            p_score         IN NUMBER
--            p_message       OUT VARCHAR2
-- Rules    : R5, R6, R8, R9
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  NUMBER,
  p_message       OUT VARCHAR2
) IS
  v_score      NUMBER := p_score;      -- p_score is IN, so work on a copy
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_grade      enrollments.grade%TYPE;
BEGIN
  -- context for the log (stays NULL if the enrollment does not exist)
  BEGIN
    SELECT student_id, course_id, score
    INTO   v_student_id, v_course_id, v_old_score
    FROM   enrollments WHERE enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL;
  END;

  -- R5: range check
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': score ' || p_score || ' outside 0-100');
    p_message := 'Rejected: score must be between 0 and 100';
    RETURN;
  END IF;

  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  UPDATE enrollments
  SET    score = v_score, grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment not found';
  ELSE
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Old score: ' || NVL(TO_CHAR(v_old_score), 'none') || ', new score: ' || v_score);
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates a student's GPA from graded scores
-- Params   : p_student_id IN students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7, R8, R9
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
) IS
  v_avg NUMBER;
BEGIN
  SELECT gpa INTO p_old_gpa
  FROM   students WHERE student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN                      -- nothing graded: no change
    p_new_gpa := p_old_gpa;
  ELSE
    p_new_gpa := ROUND(LEAST(v_avg / 25, 4), 2);
    IF p_new_gpa <> NVL(p_old_gpa, -1) THEN
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'none') || ', new GPA: ' || p_new_gpa);
    END IF;
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN                    -- unknown student
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/
