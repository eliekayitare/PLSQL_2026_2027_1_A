-- SCRIPT  : 03_procedures.sql   (Phase 2 - Core procedures)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Project : Assignment 4 - The AUCA Registrar Module
-- Run as  : LECTURER on XEPDB1 (after 01 and 02)
-- Note    : R9 - no procedure here issues COMMIT or ROLLBACK;
--           the calling program decides whether to save or undo.

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG (the only place that logs)
-- Params : p_action     IN registrar_log.action%TYPE
--          p_student_id IN registrar_log.student_id%TYPE
--          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--          p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules : R8 (logged_by = USER and logged_at = SYSDATE come from the
--         column defaults), R9 (no COMMIT)
-- Author : MUTAMU KEZA Belinda | ID: 28774

CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and returns it in the same parameter

CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
)
IS
  c_step CONSTANT NUMBER := 0.5;
BEGIN
  IF p_score IS NOT NULL THEN
    p_score := ROUND(p_score / c_step) * c_step;
  END IF;
END pr_round_score;
/

-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if fn_can_enroll says 'OK';
--           otherwise inserts nothing and logs the rejection reason

CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  c_active CONSTANT enrollments.status%TYPE := 'Active';
  v_result VARCHAR2(100);
  v_code   courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), NULL, NULL, c_active);

    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

    pr_log_action(p_action     => 'ENROLL',
                  p_student_id => p_student_id,
                  p_course_id  => p_course_id,
                  p_details    => 'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  ELSE
    pr_log_action(p_action     => 'ENROLL_REJECTED',
                  p_student_id => p_student_id,
                  p_course_id  => p_course_id,
                  p_details    => v_result);
    p_message := 'Rejected: ' || v_result;
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN        -- safety net: UNIQUE(student_id, course_id) hit by a concurrent session
    pr_log_action(p_action     => 'ENROLL_REJECTED',
                  p_student_id => p_student_id,
                  p_course_id  => p_course_id,
                  p_details    => 'ALREADY ENROLLED');
    p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/

-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade

CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  c_min_score CONSTANT NUMBER := 0;
  c_max_score CONSTANT NUMBER := 100;

  v_student enrollments.student_id%TYPE;
  v_course  enrollments.course_id%TYPE;
  v_old     enrollments.score%TYPE;
  v_score   enrollments.score%TYPE;
  v_grade   enrollments.grade%TYPE;

  -- 91 -> '91', 87.5 -> '87.5', 0.5 -> '0.5' (plain TO_CHAR would give '.5')
  FUNCTION f_fmt (p_n IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN RTRIM(TO_CHAR(p_n, 'FM990.99'), '.');
  END f_fmt;
BEGIN
  -- Context for the log only (student, course, old score). A missing row is
  -- NOT handled here: the UPDATE below detects it with SQL%ROWCOUNT.
  BEGIN
    SELECT student_id, course_id, score
    INTO   v_student, v_course, v_old
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END;

  -- R5: valid range
  IF p_score IS NULL OR p_score < c_min_score OR p_score > c_max_score THEN
    pr_log_action(p_action     => 'SCORE_REJECTED',
                  p_student_id => v_student,
                  p_course_id  => v_course,
                  p_details    => 'Enrollment ' || p_enrollment_id || ': score '
                                  || NVL(f_fmt(p_score), 'NULL') || ' is outside 0-100');
    p_message := 'Rejected: score must be between 0 and 100';
    RETURN;
  END IF;

  v_score := p_score;
  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  UPDATE enrollments
  SET    score = v_score,
         grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN               -- must be tested right after the UPDATE
    pr_log_action(p_action     => 'SCORE_REJECTED',
                  p_student_id => NULL,
                  p_course_id  => NULL,
                  p_details    => 'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment not found';
  ELSE
    pr_log_action(p_action     => 'SCORE',
                  p_student_id => v_student,
                  p_course_id  => v_course,
                  p_details    => 'Enrollment ' || p_enrollment_id || ': '
                                  || NVL(f_fmt(v_old), 'none') || ' -> ' || f_fmt(v_score));
    p_message := 'Score saved: ' || f_fmt(v_score) || ' (' || v_grade || ')';
  END IF;
END pr_record_score;
/

-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recomputes a student's GPA from graded scores and stores it if it changed

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_divisor CONSTANT NUMBER             := 25;
  c_max_gpa CONSTANT students.gpa%TYPE  := 4;

  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
  v_avg NUMBER;
BEGIN
  BEGIN
    SELECT gpa INTO v_old FROM students WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
      RETURN;
  END;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN                  -- nothing graded: GPA is left alone
    v_new := v_old;
  ELSE
    v_new := LEAST(ROUND(v_avg / c_divisor, 2), c_max_gpa);

    IF v_old IS NULL OR v_new <> v_old THEN
      UPDATE students SET gpa = v_new WHERE student_id = p_student_id;
      pr_log_action(p_action     => 'GPA_UPDATE',
                    p_student_id => p_student_id,
                    p_details    => 'GPA ' || NVL(TO_CHAR(v_old, 'FM0.00'), 'none')
                                    || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
    END IF;
  END IF;

  p_old_gpa := v_old;
  p_new_gpa := v_new;
END pr_recalculate_gpa;
/

-- Compilation check: first query returns NO rows, second shows VALID

SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

-- 2.2 Test block: 87.3 must contain 87.5 after the call

DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);
END;
/

-- Smoke test of the other procedures (everything is rolled back).
-- Expected: Enrolled: Jack Anderson in CS202 / Rejected: ALREADY ENROLLED /
--           Score saved: 87.5 (B) / Rejected: score must be between 0 and 100 /
--           GPA 2.8 -> 3.05 / log: one row per action

DECLARE
  v_message VARCHAR2(200);
  v_old     students.gpa%TYPE;
  v_new     students.gpa%TYPE;
  v_enr     enrollments.enrollment_id%TYPE;
BEGIN
  pr_enroll_student(1010, 103, v_message);  DBMS_OUTPUT.PUT_LINE(v_message);
  pr_enroll_student(1001, 101, v_message);  DBMS_OUTPUT.PUT_LINE(v_message);

  SELECT enrollment_id INTO v_enr
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  pr_record_score(v_enr, 87.3, v_message);  DBMS_OUTPUT.PUT_LINE(v_message);
  pr_record_score(5, 105, v_message);       DBMS_OUTPUT.PUT_LINE(v_message);

  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('GPA ' || v_old || ' -> ' || v_new);

  FOR r IN (SELECT action, COUNT(*) AS n FROM registrar_log GROUP BY action ORDER BY action) LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(r.action, 16) || r.n);
  END LOOP;

  ROLLBACK;                               -- the test script (not the procedures) decides
END;
/

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;   -- expect 75
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log; -- expect 0
