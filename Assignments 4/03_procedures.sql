NAMES: MURISA-FRANCINE
ID:20252SEN107

CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details,
                             logged_by, logged_at)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/
SHOW ERRORS PROCEDURE pr_log_action


CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
  IF p_score IS NOT NULL THEN
    p_score := ROUND(p_score * 2) / 2;
  END IF;
END pr_round_score;
/
SHOW ERRORS PROCEDURE pr_round_score

CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_check       VARCHAR2(30);
  v_course_code courses.course_code%TYPE;
BEGIN
  v_check := fn_can_enroll(p_student_id, p_course_id);

  IF v_check = 'OK' THEN
    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, status, grade, score)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            TRUNC(SYSDATE), 'Active', NULL, NULL);

    SELECT course_code INTO v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;

    p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                 || ' in ' || v_course_code;
    pr_log_action(p_action     => 'ENROLL',
                  p_student_id => p_student_id,
                  p_course_id  => p_course_id,
                  p_details    => p_message);
  ELSE
    p_message := 'Rejected: ' || v_check;
    pr_log_action(p_action     => 'ENROLL_REJECTED',
                  p_student_id => p_student_id,
                  p_course_id  => p_course_id,
                  p_details    => v_check);
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    -- e.g. ENROLLMENT_SEQ behind the existing IDs: nothing inserted
    p_message := 'Rejected: DUPLICATE ENROLLMENT ID';
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                  'DUP_VAL_ON_INDEX on enrollment insert');
END pr_enroll_student;
/
SHOW ERRORS PROCEDURE pr_enroll_student


CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  v_score      enrollments.score%TYPE := p_score;
  v_old_score  enrollments.score%TYPE;
  v_grade      enrollments.grade%TYPE;
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
BEGIN

  SELECT MAX(score), MAX(student_id), MAX(course_id)
  INTO   v_old_score, v_student_id, v_course_id
  FROM   enrollments
  WHERE  enrollment_id = p_enrollment_id;

  -- R5: range check
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                 || ' is outside 0-100';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': ' || p_message);
    RETURN;
  END IF;

  pr_round_score(v_score);              
  v_grade := fn_letter_grade(v_score);  

  UPDATE enrollments
  SET    score = v_score,
         grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL, p_message);
  ELSE
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': old score '
                  || NVL(TO_CHAR(v_old_score), 'NULL')
                  || ', new score ' || v_score || ' (' || v_grade || ')');
  END IF;
END pr_record_score;
/
SHOW ERRORS PROCEDURE pr_record_score


CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  v_avg NUMBER;
BEGIN
  SELECT gpa INTO p_old_gpa
  FROM   students
  WHERE  student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN          
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4);

  IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
    UPDATE students
    SET    gpa = p_new_gpa
    WHERE  student_id = p_student_id;

    pr_log_action(p_action     => 'GPA_UPDATE',
                  p_student_id => p_student_id,
                  p_details    => 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                                  || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN          
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/
SHOW ERRORS PROCEDURE pr_recalculate_gpa


DECLARE
  v_score enrollments.score%TYPE := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);
END;
/


DECLARE
  v_msg  VARCHAR2(200);
  v_old  students.gpa%TYPE;
  v_new  students.gpa%TYPE;
BEGIN
  pr_log_action('ENROLL', 1001);                         -- defaults used
  pr_log_action(p_action => 'SCORE', p_student_id => 1001,
                p_details => 'pr_log_action test, named notation'); -- named
  pr_enroll_student(1001, 101, v_msg);
  DBMS_OUTPUT.PUT_LINE('pr_enroll_student 1001/101 : ' || v_msg);
  pr_record_score(1, 150, v_msg);
  DBMS_OUTPUT.PUT_LINE('pr_record_score 1/150      : ' || v_msg);
  pr_record_score(p_enrollment_id => 1, p_score => 88.74, p_message => v_msg);
  DBMS_OUTPUT.PUT_LINE('pr_record_score 1/88.74    : ' || v_msg);
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('pr_recalculate_gpa 1001    : ' || v_old || ' -> ' || v_new);
END;
/
COLUMN action    FORMAT A16
COLUMN details   FORMAT A55
COLUMN logged_by FORMAT A10
SELECT action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI') AS logged_at
FROM   registrar_log ORDER BY log_id;
ROLLBACK;
