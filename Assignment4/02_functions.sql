--Phase 1: Helper Functions 
---======================================
----PHASE1
--function1:fn_letter_grade
--purpose:convert score to letter grade
--return:varchar2
-- author; Gashemeza james || 20252SEN062
--=======================================

create or replace function fn_letter_grade(p_score NUMBER )return varchar2 is
v_grade varchar2(10);
begin
 IF p_score IS null then
return null;
elsif p_score>=90 then 
v_grade:='a';
elsif p_score>=80 and p_score<90 then
v_grade:='C';
elsif p_score>=70 and p_score<80 then
v_grade:='C';
elsif p_score>=60 and p_score<70 then
v_grade:='C';
else
v_grade:='F';
end if;
return(' grade is '||v_grade);
end;
/

set serveroutput on
accept score number prompt'enter the score';
declare
v_score number:=&score;
v_grade varchar2(10);
begin
dbms_output.put_line(fn_letter_grade(v_score ||  v_grade));
end;
/
-----================================
----function2:fn_student_name
--purpose:return student has matching id;
--FN_STUDENT_ID parameter P_STUDENT_ID
 --author; Gashemeza james || 20252SEN062
---=======================================

create or replace function fn_student_name(p_student_id number) return varchar2 is
v_stud students%rowtype;
begin
select * into v_stud from students where student_id=p_student_id;
return(p_student_id||' ' ||v_stud.first_name ||' ' ||v_stud.last_name);
exception
when no_data_found then
return('unkown student');
end;
/

set serveroutput on;
accept  stud number prompt'enter the stud';
declare
v_stud number:=&stud;
v_first_name varchar2(50);
v_last_name varchar2(40);
begin
dbms_output.put_line(fn_student_name(v_stud ||v_first_name ||' '|| v_last_name));
end;
/

--=========================================
---function 3:fn_seats_left
---purpose: difference btn max_student and course enrolled
---parameter:p_course_id;
----author; Gashemeza james || 20252SEN062
--============================================

create or replace function fn_seats_left(p_course_id  number) return varchar2 is
v_course courses%rowtype;
v_enroll number;
begin
select * into v_course from courses where course_id=p_course_id;
select count(*) into v_enroll from enrollments where course_id=p_course_id and status='active';
return v_course.max_students-v_enroll||' '||v_course.course_name;
exception
when no_data_found then
return ('null');
end;
/

accept co_id number prompt'enter the co_id';
declare
v_course_id number:=&co_id;
v_course_name varchar2(40);
begin
dbms_output.put_line(fn_seats_left(v_course_id ||v_course_name));
end;
/

----==========================
----FUNCTION4:fn_student_average;
--purpose:calcularate the average of graded students;
---parameter:p_student_id
--return:varchar2
--Gashemeza james | 20252sen062
--==============================

create or replace function fn_student_average(p_student_id number) return varchar2 is
v_stud students%rowtype;
v_graded_average number;
begin
select * into v_stud from students where student_id=p_student_id;
select round(avg(score),2) into v_graded_average from enrollments where student_id=p_student_id 
and score is not null;
return v_graded_average||' '||v_stud.first_name||' '||v_stud.last_name;
exception
when no_data_found then
return null;
end;
/

 accept stud number prompt'enter the stud';
 declare
 v_studid number:=&stud;
 begin
 dbms_output.put_line(fn_student_average(v_studid));
 end;
 /
 
 -- ===========================================
-- FUNCTION5: fn_can_enroll
-- Purpose : tells whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or the FIRST failing check, in order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
--           'COURSE NOT FOUND', 'ALREADY ENROLLED',
--           'COURSE FULL', 'GPA TOO LOW'
--Rule:R1,R2,R3,R4
-----author; Gashemeza james || 20252SEN062;
--================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
)
RETURN VARCHAR2 IS

    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_code courses.course_code%TYPE;
    v_existing NUMBER;
begin

begin
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' OR v_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
        SELECT course_code
        INTO v_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;
    SELECT COUNT(*)
    INTO v_existing
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

IF v_existing > 0 THEN
 RETURN 'ALREADY ENROLLED';
 END if;
IF fn_seats_left(p_course_id) <= 0 THEN
 RETURN 'COURSE FULL';
END IF;

IF REGEXP_SUBSTR(v_code, '[0-9]') = '5'
AND NVL(v_gpa, 0) < 3.0 THEN
 RETURN 'GPA TOO LOW';
 END IF;
RETURN 'OK';

END;
/


--one query that returns call each function
SELECT s.student_id, c.course_code,
fn_letter_grade(e.score) AS letter_grade,
fn_student_name(s.student_id) AS student_name,
fn_seats_left(c.course_id) AS seats_left,
 fn_student_average(s.student_id) AS student_average,
fn_can_enroll(s.student_id, c.course_id) AS enrollment_status
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;