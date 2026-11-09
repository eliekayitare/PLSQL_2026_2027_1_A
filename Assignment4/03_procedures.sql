
--Phase2 Core Procedures
-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts one row into REGISTRAR_LOG
-- Parameter  : p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER DEFAULT NULL,
--           p_details IN VARCHAR2 DEFAULT NULL
-- Rules   :8
-- author; Gashemeza james || 20252SEN062
create or replace procedure pr_log_action (
p_action     in registrar_log.action%type,
p_student_id in registrar_log.student_id%type,
p_course_id  in registrar_log.course_id%type default null,
p_details    in registrar_log.details%type default null
)
IS
BEGIN
insert into registrar_log
values (registrar_log_seq.nextval,
p_action,p_student_id,p_course_id, p_details, USER, SYSDATE);
END;
/

--=============================
--2.2 procedure:pr_round_score
--parameter:p_score in number,
--Rule:5
-- author; Gashemeza james || 20252SEN062
--======================================
create or replace procedure  pr_round_score(p_score in out number)is
begin
p_score:=round(p_score*2)/2;
end;
/

--=============================
--2.3 procedure:pr_enrollment_student

--parameter:p_student_id in number,p_course_id in number,p_message out varchar
-- author; Gashemeza james || 20252SEN062
--======================================

create or replace procedure  pr_enroll_student(p_student_id in number,p_course_id in number,
p_message out varchar2)is
v_result varchar(30);
v_course_code COURSES.COURSE_CODE%type;

BEGIN
v_result := fn_can_enroll(p_student_id, p_course_id);

if v_result = 'ok' then
select course_code
into v_course_code
from courses
where course_id = p_course_id;

insert into enrollments (
enrollment_id,
student_id,
course_id,
enrollment_date,
status
)
VALUES (
enrollment_seq.nextval,
p_student_id,
p_course_id,
SYSDATE,
'Active'
);

p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;

pr_log_action('ENROLL', p_student_id, p_course_id, NULL);

ELSE

p_message := 'Rejected: ' || v_result;

pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);

end if;

end pr_enroll_student;
/

--2.4
--=============================
--2.4 procedure:pr_record_score
--parameter:p_enrollment_id in number,p_score in number,p_message out varchar2
--Rule:5
-- author; Gashemeza james || 20252SEN062
--======================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score IN NUMBER,
    p_message OUT VARCHAR2)IS
    v_enrollment enrollments%ROWTYPE;
    v_new_score NUMBER;
    v_grade VARCHAR2(10);
BEGIN
    SELECT *INTO v_enrollment FROM enrollments
    WHERE enrollment_id = p_enrollment_id;
IF p_score < 0 OR p_score > 100 OR p_score IS NULL THEN
p_message := 'Rejected: Invalid score';
pr_log_action(
            'SCORE_REJECTED',
            v_enrollment.student_id,
            v_enrollment.course_id,
            'Invalid score: ' || p_score
        );

    ELSE

v_new_score := p_score;

pr_round_score(v_new_score);

v_grade := fn_letter_grade(v_new_score);

 UPDATE enrollments
SET score = v_new_score,
 grade = v_grade
WHERE enrollment_id = p_enrollment_id;

pr_log_action('SCORE',v_enrollment.student_id,v_enrollment.course_id,
'Old score: ' || NVL(TO_CHAR(v_enrollment.score), 'NULL') ||
', New score: ' || TO_CHAR(v_new_score) );
  p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
 END IF;

EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: Enrollment not found';
pr_log_action( 'SCORE_REJECTED',NULL, NULL,'Enrollment ID not found: ' || p_enrollment_id);
END;
/

--2.5
--=============================
--2.5 procedure:pr_recalculate_gpa
--parameter:p_student_id in number,p_old_gpa out number,p_new_gpa out number;
--Rule:7
-- author; Gashemeza james || 20252SEN062
--======================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa OUT NUMBER,
    p_new_gpa OUT NUMBER
)
IS
    v_current_gpa students.gpa%TYPE;
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;
    p_old_gpa := v_current_gpa;
    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := v_current_gpa;
    ELSE
        p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);
        IF NVL(p_old_gpa, 0) <> p_new_gpa THEN
            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            pr_log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa) );
 END IF;
 END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
END;
/



