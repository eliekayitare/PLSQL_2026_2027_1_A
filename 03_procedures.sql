-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 03_procedures.sql   (Phase 2 - core procedures)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG (the only place in the
--           module that inserts into the log)
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8, R9
-- Author  : Umubyeyi Alida | ID: 26459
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
-- Purpose : rounds a score to the nearest 0.5 (87.3 -> 87.5, 91.2 -> 91)
-- Params  : p_score IN OUT NUMBER  (value in, rounded value out;
--                                   NULL stays NULL)
-- Rules   : R5
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
   p_score IN OUT NUMBER
)
IS
BEGIN
   p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if fn_can_enroll says 'OK';
--           otherwise rejects. Every attempt is logged.
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--             'Enrolled: <student name> in <course code>'  or
--             'Rejected: <reason>'
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Umubyeyi Alida | ID: 26459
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
      SELECT course_code
      INTO   v_course_code
      FROM   courses
      WHERE  course_id = p_course_id;

      INSERT INTO enrollments
             (enrollment_id, student_id, course_id, enrollment_date,
              grade, score, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
              NULL, NULL, 'Active');

      p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                   || ' in ' || v_course_code;

      pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
   ELSE
      p_message := 'Rejected: ' || v_check;
      pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
   END IF;
EXCEPTION
   -- safety net: someone inserted the same pair between the check
   -- and the INSERT (UNIQUE(student_id, course_id) fires)
   WHEN DUP_VAL_ON_INDEX THEN
      p_message := 'Rejected: ALREADY ENROLLED';
      pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                    'ALREADY ENROLLED');
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : saves a score (and its letter grade) for one enrollment
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
--             'Score saved: <score> (<grade>)'  or  'Rejected: <reason>'
-- Rules   : R5 (range + pr_round_score), R6 (fn_letter_grade), R8, R9
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
   p_enrollment_id IN  enrollments.enrollment_id%TYPE,
   p_score         IN  enrollments.score%TYPE,
   p_message       OUT VARCHAR2
)
IS
   v_score       NUMBER := p_score;       -- local copy: IN params are read-only
   v_grade       enrollments.grade%TYPE;
   v_old_score   enrollments.score%TYPE;
   v_student_id  enrollments.student_id%TYPE;
   v_course_id   enrollments.course_id%TYPE;
BEGIN
   -- Read the current row for the log. MAX() over zero rows returns NULLs
   -- instead of raising NO_DATA_FOUND, so a missing ID is detected later
   -- with SQL%ROWCOUNT, as required.
   SELECT MAX(student_id), MAX(course_id), MAX(score)
   INTO   v_student_id, v_course_id, v_old_score
   FROM   enrollments
   WHERE  enrollment_id = p_enrollment_id;

   -- R5: range check
   IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
      p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                   || ' is outside 0-100, score unchanged';
      pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': score '
                    || NVL(TO_CHAR(p_score), 'NULL') || ' outside 0-100');
      RETURN;
   END IF;

   -- R5: round to nearest 0.5, R6: letter grade
   pr_round_score(v_score);
   v_grade := fn_letter_grade(v_score);

   UPDATE enrollments
   SET    score = v_score,
          grade = v_grade
   WHERE  enrollment_id = p_enrollment_id;

   IF SQL%ROWCOUNT = 0 THEN
      p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
      pr_log_action('SCORE_REJECTED', NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found (score '
                    || TO_CHAR(p_score) || ')');
   ELSE
      p_message := 'Score saved: ' || TO_CHAR(v_score) || ' (' || v_grade || ')';
      pr_log_action('SCORE', v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': old score '
                    || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> new score '
                    || TO_CHAR(v_score) || ' (' || v_grade || ')');
   END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates and stores one student's GPA
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE  (GPA before)
--           p_new_gpa    OUT students.gpa%TYPE  (GPA after)
--           No graded course -> both OUT = current GPA, nothing changes.
--           Unknown student  -> both OUT = NULL.
-- Rules   : R7 (via fn_student_average), R8, R9
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
   p_student_id IN  students.student_id%TYPE,
   p_old_gpa    OUT students.gpa%TYPE,
   p_new_gpa    OUT students.gpa%TYPE
)
IS
   v_avg NUMBER;
BEGIN
   SELECT gpa
   INTO   p_old_gpa
   FROM   students
   WHERE  student_id = p_student_id;

   v_avg := fn_student_average(p_student_id);

   IF v_avg IS NULL THEN                 -- nothing graded: keep current GPA
      p_new_gpa := p_old_gpa;
      RETURN;
   END IF;

   p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4);   -- R7

   IF p_old_gpa IS NULL OR p_new_gpa != p_old_gpa THEN
      UPDATE students
      SET    gpa = p_new_gpa
      WHERE  student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                    || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
   END IF;
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'PROCEDURE'
AND    object_name LIKE 'PR\_%' ESCAPE '\'
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- Test 2.2 : pr_round_score (IN OUT)
-- ---------------------------------------------------------------------
DECLARE
   v_score NUMBER := 87.3;
BEGIN
   DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
   pr_round_score(v_score);
   DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);   -- 87.5

   v_score := 91.2;
   pr_round_score(v_score);
   DBMS_OUTPUT.PUT_LINE('91.2 becomes ' || v_score);              -- 91

   v_score := 72.75;
   pr_round_score(v_score);
   DBMS_OUTPUT.PUT_LINE('72.75 becomes ' || v_score);             -- 73
END;
/

-- ---------------------------------------------------------------------
-- Smoke test of 2.1, 2.3, 2.4, 2.5 (undone at the end)
-- ---------------------------------------------------------------------
DECLARE
   v_msg      VARCHAR2(200);
   v_old_gpa  students.gpa%TYPE;
   v_new_gpa  students.gpa%TYPE;
BEGIN
   pr_enroll_student(1010, 103, v_msg);
   DBMS_OUTPUT.PUT_LINE('pr_enroll_student(1010,103) : ' || v_msg);

   pr_enroll_student(p_student_id => 1001, p_course_id => 101, p_message => v_msg);
   DBMS_OUTPUT.PUT_LINE('pr_enroll_student(1001,101) : ' || v_msg);

   pr_record_score(3, 91.2, v_msg);
   DBMS_OUTPUT.PUT_LINE('pr_record_score(3, 91.2)    : ' || v_msg);

   pr_record_score(5, 105, v_msg);
   DBMS_OUTPUT.PUT_LINE('pr_record_score(5, 105)     : ' || v_msg);

   pr_record_score(9999, 80, v_msg);
   DBMS_OUTPUT.PUT_LINE('pr_record_score(9999, 80)   : ' || v_msg);

   pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
   DBMS_OUTPUT.PUT_LINE('pr_recalculate_gpa(1001)    : ' || v_old_gpa || ' -> ' || v_new_gpa);

   pr_recalculate_gpa(9999, v_old_gpa, v_new_gpa);
   DBMS_OUTPUT.PUT_LINE('pr_recalculate_gpa(9999)    : ' || NVL(TO_CHAR(v_old_gpa), 'NULL')
                        || ' -> ' || NVL(TO_CHAR(v_new_gpa), 'NULL'));
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
FROM   registrar_log
ORDER  BY log_id;

ROLLBACK;