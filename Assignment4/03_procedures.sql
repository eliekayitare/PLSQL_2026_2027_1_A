
 -- phase 2 core procedures
-- 2.1)  pr_log_action
-- rules: R8, R9
CREATE OR REPLACE PROCEDURE pr_log_action (p_action IN registrar_log.action%TYPE,
p_student_id IN registrar_log.student_id%TYPE, p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
p_details IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at) 
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE);
END;
/

--  2.2) pr_round_score
-- R5
-- parameters p_score in out
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT enrollments.score%TYPE) IS
BEGIN
IF p_score IS NOT NULL THEN
p_score := ROUND(p_score * 2) / 2;
 END IF;
END;
/

SET SERVEROUTPUT ON
DECLARE
v_score NUMBER := 87.3;
BEGIN
pr_round_score(v_score);
DBMS_OUTPUT.PUT_LINE('pr_round_score: 87.3 =' || v_score);   
pr_log_action('ENROLL', 1001, 101, 'test row');
 pr_log_action('GPA_UPDATE', 1001);                            
  ROLLBACK;
END;
/
-- test block
SELECT COUNT(*) AS log_rows_after_rollback FROM registrar_log;  


-- 2.3)  create procedure pr_enroll_student
CREATE OR REPLACE PROCEDURE pr_enroll_student (p_student_id IN students.student_id%TYPE,
p_course_id  IN  courses.course_id%TYPE, p_message    OUT VARCHAR2) IS
v_result VARCHAR2(40);
v_code   courses.course_code%TYPE;
BEGIN
v_result := fn_can_enroll(p_student_id, p_course_id);
 IF v_result = 'OK' THEN
INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), 'Active', NULL, NULL);
 SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
ELSE
pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
p_message := 'Rejected: ' || v_result;
END IF;
END;
/

SET SERVEROUTPUT ON
DECLARE
v_msg VARCHAR2(200);
BEGIN
pr_enroll_student(1010, 103, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg); 
pr_enroll_student(1001, 101, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg); 
pr_enroll_student(9999, 101, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg); 
END;
/

SELECT action, student_id, course_id, details FROM registrar_log ORDER BY log_id;
SELECT COUNT(*) AS enrollments_now FROM enrollments;   

ROLLBACK;

SELECT COUNT(*) AS enrollments_after FROM enrollments; 
SELECT COUNT(*) AS log_after FROM registrar_log;       

-- 2.4 procedure: pr_record_score
CREATE OR REPLACE PROCEDURE pr_record_score (p_enrollment_id IN  enrollments.enrollment_id%TYPE,
p_score IN enrollments.score%TYPE, p_message OUT VARCHAR2) IS
v_score      enrollments.score%TYPE := p_score;
v_old_score  enrollments.score%TYPE;
v_student_id enrollments.student_id%TYPE;
v_course_id  enrollments.course_id%TYPE;
v_grade      enrollments.grade%TYPE;
BEGIN
-- Aggregates always return one row (NULLs when the enrollment is missing)
SELECT MAX(student_id), MAX(course_id), MAX(score) INTO v_student_id, v_course_id, v_old_score
FROM enrollments WHERE enrollment_id = p_enrollment_id;
 -- R5: score must be between 0 and 100
IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
'Enrollment ' || p_enrollment_id || ': score ' || NVL(TO_CHAR(p_score), 'NULL') || ' is outside 0-100');
p_message := 'Rejected: score must be between 0 and 100';
RETURN;
END IF;
pr_round_score(v_score);
v_grade := fn_letter_grade(v_score);
UPDATE enrollments
SET score = v_score, grade = v_grade WHERE enrollment_id = p_enrollment_id;
IF SQL%ROWCOUNT = 0 THEN
pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found'); 
p_message := 'Rejected: enrollment not found';
ELSE
pr_log_action('SCORE', v_student_id, v_course_id, 'Enrollment ' || p_enrollment_id || ': old score '
|| NVL(TO_CHAR(v_old_score), 'NULL') || ', new score ' || v_score);
 p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.') || ' (' || v_grade || ')';
END IF;
END;
/

SET SERVEROUTPUT ON
DECLARE
 v_msg    VARCHAR2(200);
 v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
pr_enroll_student(1010, 103, v_msg);
SELECT enrollment_id INTO v_enr_id FROM enrollments WHERE
student_id = 1010 AND course_id = 103;
 pr_record_score(v_enr_id, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('87.3 -> ' || v_msg);  -- Score saved: 87.5 (B)
 pr_record_score(3,        91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('91.2 -> ' || v_msg);  -- Score saved: 91 (A)
 pr_record_score(5,        105,  v_msg);  DBMS_OUTPUT.PUT_LINE('105  -> ' || v_msg);  -- Rejected: score must be between 0 and 100
 pr_record_score(9999,     80,   v_msg);  DBMS_OUTPUT.PUT_LINE('9999 -> ' || v_msg);  -- Rejected: enrollment not found
END;
/

SELECT action, student_id, course_id, details FROM registrar_log ORDER BY log_id;

ROLLBACK;

SELECT COUNT(*) AS log_after FROM registrar_log;   


-- 2.5)pr_recalculate_gpa
-- create procedure
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(p_student_id IN
students.student_id%TYPE, p_old_gpa OUT students.gpa%TYPE, p_new_gpa OUT students.gpa%TYPE) IS
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
v_avg NUMBER;
BEGIN
SELECT gpa INTO v_old FROM students WHERE student_id = p_student_id;
v_avg := fn_student_average(p_student_id);
IF v_avg IS NULL THEN                       
p_old_gpa := v_old;
p_new_gpa := v_old;
RETURN;
END IF;
 v_new := LEAST(ROUND(v_avg / 25, 2), 4);    -- R7
p_old_gpa := v_old;
p_new_gpa := v_new;
IF NVL(v_old, -1) <> v_new THEN
UPDATE students SET gpa = v_new WHERE student_id = p_student_id;
pr_log_action('GPA_UPDATE', p_student_id, NULL,'GPA ' || NVL(TO_CHAR(v_old, 'FM0.00'), 'NULL')
|| ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END IF;
EXCEPTION
WHEN NO_DATA_FOUND THEN                  
 p_old_gpa := NULL;
 p_new_gpa := NULL;
END;
/

SET SERVEROUTPUT ON
DECLARE
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
BEGIN
pr_recalculate_gpa(1001, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('1001: ' || v_old || ' -> ' || v_new); 
pr_recalculate_gpa(1016, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('1016: ' || v_old || ' -> ' || v_new);
pr_recalculate_gpa(9999, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('9999: ' || NVL(TO_CHAR(v_old), 'NULL') || ' -> ' || NVL(TO_CHAR(v_new), 'NULL'));
END;
/

SELECT action, student_id, details FROM registrar_log ORDER BY log_id;

SELECT student_id, gpa FROM students WHERE student_id IN (1001, 1016);

ROLLBACK;
 -- GPA back to the original
SELECT student_id, gpa FROM students WHERE student_id IN (1001, 1016); 

SELECT COUNT(*) AS log_after FROM registrar_log;                        


