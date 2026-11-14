-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts one row into REGISTRAR_LOG
-- Params  : p_action IN VARCHAR2,
--           p_student_id IN NUMBER,
--           p_course_id IN NUMBER DEFAULT NULL,
--           p_details IN VARCHAR2 DEFAULT NULL
-- Rules   : R8
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action(
p_action IN VARCHAR2,
p_student_id IN NUMBER,
p_course_id IN NUMBER DEFAULT NULL,
p_details IN VARCHAR2 DEFAULT NULL
) AS

BEGIN
INSERT INTO registrar_log (
log_id,
action,
student_id,
course_id,
details
)
VALUES (
registrar_log_seq.NEXTVAL,
p_action,
p_student_id,
p_course_id,
p_details
);

END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Round the score to the nearest 0.5
-- Params  :  p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score(
p_score IN OUT NUMBER
) AS
BEGIN
p_score := ROUND(p_score * 2) / 2;
END pr_round_score;


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enroll a student in a course
-- Params  : p_student_id IN, p_course_id IN,
--           p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8, R9
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student(
p_student_id IN STUDENTS.STUDENT_ID%TYPE,
p_course_id IN COURSES.COURSE_ID%TYPE,
p_message OUT VARCHAR2
) AS
v_answer VARCHAR2(30);
v_course_code COURSES.COURSE_CODE%TYPE;

BEGIN
v_answer := fn_can_enroll(p_student_id, p_course_id);

IF v_answer = 'OK' THEN

SELECT course_code
INTO v_course_code
FROM courses
WHERE course_id = p_course_id;

INSERT INTO enrollments (
enrollment_id,
student_id,
course_id,
enrollment_date,
status
)
VALUES (
enrollment_seq.NEXTVAL,
p_student_id,
p_course_id,
SYSDATE,
'Active'
);

p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;

pr_log_action('ENROLL', p_student_id, p_course_id, NULL);

ELSE

p_message := 'Rejected: ' || v_answer;

pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_answer);

END IF;

END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Record a score for a student in a course
-- Params  : p_enrollment_id IN NUMBER,p_score IN NUMBERp_message OUT VARCHAR2
-- Rules   : R5, R8, R9
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score(
p_enrollment_id IN NUMBER,
p_score IN NUMBER,
p_message OUT VARCHAR2
) AS
v_score NUMBER;
v_grade VARCHAR2(2);
v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
v_course_id ENROLLMENTS.COURSE_ID%TYPE;
v_old_score ENROLLMENTS.SCORE%TYPE;
v_count NUMBER;

BEGIN

SELECT COUNT(*)
INTO v_count
FROM enrollments
WHERE enrollment_id = p_enrollment_id;

IF v_count > 0 THEN
SELECT student_id, course_id, score
INTO v_student_id, v_course_id, v_old_score
FROM enrollments
WHERE enrollment_id = p_enrollment_id;
END IF;

IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

p_message := 'Rejected: Score must be between 0 and 100';

pr_log_action(
'SCORE_REJECTED',
v_student_id,
v_course_id,
'Invalid score: ' || p_score
);

ELSE

v_score := p_score;
pr_round_score(v_score);
v_grade := fn_letter_grade(v_score);

UPDATE enrollments
SET score = v_score,
grade = v_grade
WHERE enrollment_id = p_enrollment_id;

IF SQL%ROWCOUNT = 0 THEN

p_message := 'Rejected: Enrollment not found';

pr_log_action(
'SCORE_REJECTED',
NULL,
NULL,
'Enrollment not found: ' || p_enrollment_id
);

ELSE

p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';

pr_log_action(
'SCORE',
v_student_id,
v_course_id,
'Old Score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
', New Score: ' || v_score
);

END IF;
END IF;
END pr_record_score;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculate a student's GPA
-- Params  : p_student_id IN,p_old_gpa OUT,p_new_gpa OUT
-- Rules   : R7, R8, R9
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
p_student_id IN STUDENTS.STUDENT_ID%TYPE,
p_old_gpa OUT STUDENTS.GPA%TYPE,
p_new_gpa OUT STUDENTS.GPA%TYPE
) AS
v_average NUMBER;

BEGIN
SELECT gpa
INTO p_old_gpa
FROM students
WHERE student_id = p_student_id;
v_average := fn_student_average(p_student_id);

IF v_average IS NULL THEN
p_new_gpa := p_old_gpa;
ELSE
p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);
IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN
UPDATE students
SET gpa = p_new_gpa
WHERE student_id = p_student_id;
pr_log_action(
'GPA_UPDATE',
p_student_id,
NULL,
'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
', New GPA: ' || p_new_gpa
);
END IF;
END IF;
END pr_recalculate_gpa;
/