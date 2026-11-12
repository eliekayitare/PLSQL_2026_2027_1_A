-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose  : writes one row to REGISTRAR_LOG
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8, R9 (no COMMIT or ROLLBACK)
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5, R9
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
) IS
BEGIN
  p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student in a course if all rules pass,
--            otherwise logs the rejection
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_course_id  IN  courses.course_id%TYPE
--            p_message    OUT VARCHAR2
-- Rules    : R1, R2, R3, R4 (via fn_can_enroll), R8, R9
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
) IS
  v_result VARCHAR2(50);
  v_code   courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    INSERT INTO enrollments
      (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
    VALUES
      (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active', NULL, NULL);

    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  ELSE
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
    p_message := 'Rejected: ' || v_result;
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds and saves a score and its letter grade
-- Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--            p_score         IN  NUMBER
--            p_message       OUT VARCHAR2
-- Rules    : R5, R6, R8, R9
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  NUMBER,
  p_message       OUT VARCHAR2
) IS
  v_score   NUMBER;
  v_old     enrollments.score%TYPE;
  v_student enrollments.student_id%TYPE;
  v_course  enrollments.course_id%TYPE;
  v_rows    NUMBER;
BEGIN

  SELECT MAX(score), MAX(student_id), MAX(course_id)
  INTO   v_old, v_student, v_course
  FROM   enrollments
  WHERE  enrollment_id = p_enrollment_id;

  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    pr_log_action('SCORE_REJECTED', v_student, v_course,
                  'Score ' || p_score || ' is outside 0-100 (enrollment ' || p_enrollment_id || ')');
    p_message := 'Rejected: score must be between 0 and 100';
  ELSE
    v_score := p_score;
    pr_round_score(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = fn_letter_grade(v_score)
    WHERE  enrollment_id = p_enrollment_id;

    v_rows := SQL%ROWCOUNT;  

    IF v_rows = 0 THEN
      pr_log_action('SCORE_REJECTED', NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found');
      p_message := 'Rejected: enrollment not found';
    ELSE
      pr_log_action('SCORE', v_student, v_course,
                    'Old: ' || NVL(TO_CHAR(v_old), 'none') || ' New: ' || v_score);
      p_message := 'Score saved: ' || v_score || ' (' || fn_letter_grade(v_score) || ')';
    END IF;
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates a student's GPA from graded scores
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7, R8, R9
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
) IS
  v_avg  NUMBER;
  v_calc NUMBER;
BEGIN
 
  BEGIN
    SELECT gpa
    INTO   p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
      RETURN;
  END;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
   
    p_new_gpa := p_old_gpa;
  ELSE
    v_calc := LEAST(ROUND(v_avg / 25, 2), 4);

    IF p_old_gpa IS NULL OR v_calc <> p_old_gpa THEN
      UPDATE students
      SET    gpa = v_calc
      WHERE  student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'Old: ' || NVL(TO_CHAR(p_old_gpa), 'none') || ' New: ' || v_calc);
    END IF;

    p_new_gpa := v_calc;
  END IF;
END pr_recalculate_gpa;
/