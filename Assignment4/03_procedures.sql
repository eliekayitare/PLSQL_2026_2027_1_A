/* ============================================================================
   ASSIGNMENT 4 - THE AUCA REGISTRAR MODULE
   Script  : 03_procedures.sql   (Phase 2 - Core procedures)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Note    : R9 - no procedure here contains COMMIT or ROLLBACK. The test
             blocks at the bottom end with ROLLBACK themselves, so running this
             script leaves the data exactly as it was (needed for Phase 4).
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG; the only place in the module
--           that inserts into the log
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8, R9
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log
         (log_id, action, student_id, course_id, details, logged_by, logged_at)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
)
IS
BEGIN
  -- Doubling turns halves into whole numbers: 87.3*2 = 174.6 -> 175 -> 87.5
  p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course after checking all the rules
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--             'Enrolled: <student name> in <course code>' or 'Rejected: <reason>'
-- Rules   : R1-R4 (through fn_can_enroll), R8 (through pr_log_action), R9
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_check        VARCHAR2(30);
  v_course_code  courses.course_code%TYPE;
BEGIN
  v_check := fn_can_enroll(p_student_id, p_course_id);

  IF v_check = 'OK' THEN
    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date,
            grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
            NULL, NULL, 'Active');

    -- fn_can_enroll already proved the course exists, so this cannot fail.
    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = p_course_id;

    p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                 || ' in ' || v_course_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    p_message := 'Rejected: ' || v_check;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    -- Safety net in case a unique constraint on (student_id, course_id)
    -- fires between the check and the insert.
    p_message := 'Rejected: ALREADY ENROLLED';
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                  'ALREADY ENROLLED (DUP_VAL_ON_INDEX)');
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2  e.g. 'Score saved: 87.5 (B)'
-- Rules   : R5 (range + pr_round_score), R6 (fn_letter_grade),
--           R8 (pr_log_action), R9
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  c_min_score  CONSTANT NUMBER := 0;
  c_max_score  CONSTANT NUMBER := 100;

  v_score      NUMBER := p_score;          -- working copy for the IN OUT call
  v_grade      enrollments.grade%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
BEGIN
  -- Read the current row only to fill the log (old score, student, course).
  -- Existence is decided below by SQL%ROWCOUNT, as the task requires.
  BEGIN
    SELECT score, student_id, course_id
      INTO v_old_score, v_student_id, v_course_id
      FROM enrollments
     WHERE enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;   -- leave the variables NULL; the UPDATE will report 0 rows
  END;

  -- R5: range check before anything is changed.
  IF p_score IS NULL OR p_score < c_min_score OR p_score > c_max_score THEN
    p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                 || ' is outside ' || c_min_score || '-' || c_max_score
                 || ', score unchanged';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': ' || p_message);
    RETURN;
  END IF;

  pr_round_score(v_score);              -- R5: nearest 0.5
  v_grade := fn_letter_grade(v_score);  -- R6

  UPDATE enrollments
     SET score = v_score,
         grade = v_grade
   WHERE enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL, p_message);
  ELSE
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id
                  || ': old score ' || NVL(TO_CHAR(v_old_score), 'NULL')
                  || ', new score ' || v_score || ' (' || v_grade || ')');
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates and stores a student's GPA from graded scores
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7 (through fn_student_average), R8 (pr_log_action), R9
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_divisor  CONSTANT NUMBER := 25;     -- R7: average / 25
  c_max_gpa  CONSTANT NUMBER := 4.00;   -- R7: cap

  v_avg      NUMBER;
BEGIN
  SELECT gpa
    INTO p_old_gpa
    FROM students
   WHERE student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
    -- No graded course: nothing changes, both OUTs carry the current GPA.
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  p_new_gpa := LEAST(ROUND(v_avg / c_divisor, 2), c_max_gpa);

  IF p_old_gpa IS NULL OR p_new_gpa != p_old_gpa THEN
    UPDATE students
       SET gpa = p_new_gpa
     WHERE student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                  || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Unknown student: report it through the OUT parameters as NULLs.
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

SHOW ERRORS

-- ============================================================================
-- Tests for Phase 2 (every block ends with ROLLBACK - the caller decides, R9)
-- ============================================================================

-- 2.2  pr_round_score: 87.3 must become 87.5
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);
  -- a few more values to show the rounding rule
  FOR r IN (SELECT 91.2 AS s FROM dual UNION ALL SELECT 74.75 FROM dual
            UNION ALL SELECT 59.24 FROM dual) LOOP
    v_score := r.s;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('  ' || r.s || ' -> ' || v_score);
  END LOOP;
END;
/

-- 2.1, 2.3, 2.4, 2.5  quick smoke test of the other procedures
DECLARE
  v_msg  VARCHAR2(400);
  v_old  students.gpa%TYPE;
  v_new  students.gpa%TYPE;
BEGIN
  pr_log_action(p_action => 'ENROLL', p_student_id => 1001,
                p_details => 'pr_log_action test (defaults used for course_id)');

  pr_enroll_student(1001, 101, v_msg);
  DBMS_OUTPUT.PUT_LINE('Enroll 1001 in 101 : ' || v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('Score 91.2 for #3  : ' || v_msg);
  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('Score 105 for #5   : ' || v_msg);
  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('Score 80 for #9999 : ' || v_msg);

  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('GPA 1001           : ' || v_old || ' -> ' || v_new);
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
  FROM registrar_log
 ORDER BY log_id;

ROLLBACK;
