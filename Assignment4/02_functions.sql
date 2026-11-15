--PHASE 1 (FUNCTION HELPER)
-- 1) fn_letter_grade
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN enrollments.score%type) 
RETURN VARCHAR2 IS
BEGIN
if p_score >= 90 then 
return 'A';
elsif p_score >= 80 and p_score <90 then
return 'B';
elsif p_score >=70 and p_score < 80 then 
return 'C';
elsif p_score >= 60 and p_score < 70 then
return 'D';
elsif p_score < 60 then 
return 'F';
else 
return null;
end if;
end;
/

-- 2) fn_student_name
create or replace function fn_student_name(p_student_id in students.student_id%type)
return varchar2 is 
v_name varchar2(100);
begin
select first_name ||' '|| last_name into v_name from students where student_id = p_student_id;
return v_name;
exception
when no_data_found then 
return 'Unknown student';
end;
/

--3) fn_seats_left
create or replace function fn_seats_left(p_course_id in courses.course_id%type)
return number is
v_max courses.max_students%type;
v_active number;
begin
--get max students for the course
select max_students into v_max from courses where course_id = p_course_id;
-- count active enrollments
select count(*) into v_active from enrollments where course_id = p_course_id
and status = 'Active';
return v_max - v_active;
exception
when no_data_found then 
return null;
end;
/

-- 4) fn_student_average
create or replace function fn_student_average(p_student_id in students.student_id%type)
return number is
v_avg number;
begin
select round(avg(score), 2) into v_avg from enrollments where student_id = p_student_id
and score is not null;
return v_avg;
end;
/

 -- fn_can_enroll
 create or replace function fn_can_enroll(p_student_id in students.student_id%type,
 p_course_id in courses.course_id%type) return varchar2 is
 v_status students.status%type;
 v_gpa students.gpa%type;
 v_code courses.course_code%type;
 v_count number;
 v_seats number;
 begin
 begin
 select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
 exception
 when no_data_found then 
 return 'STUDENT NOT FOUND';
 end;
 -- R1
 if v_status is null or v_status <> 'Active' then
 return 'STUDENT NOT ACTIVE';
 end if;
 begin
 select course_code into v_code from courses where course_id = p_course_id;
 exception
 when no_data_found then
 return 'COURSE NOT FOUND';
 end;
 --R2
 select count(*) into v_count from enrollments where student_id = p_student_id
 and course_id = p_course_id;
 if v_count > 0 then 
 return 'ALREADY ENROLLED';
 end if;
 --R3
 v_seats :=fn_seats_left(p_course_id);
 if v_seats <= 0 then
 return 'COURSE FULL';
 end if;
 -- R4
if regexp_substr(v_code, '[0-9]') = '5' and nvl(v_gpa, 0) < 3.0 then
return 'GPA TOO LOW';
end if;
return 'OK';
end;
/

--query testing all functions
SELECT s.student_id, fn_student_name(s.student_id) AS student_name,
fn_student_average(s.student_id) AS avg_score, fn_letter_grade(fn_student_average(s.student_id))
AS letter_grade, c.course_code, fn_seats_left(c.course_id) AS seats_left,
fn_can_enroll(s.student_id, c.course_id) AS can_enroll FROM students s
CROSS JOIN courses c WHERE  s.student_id IN (1001, 1010, 1016, 1049)
  AND  c.course_id  IN (101, 103, 110, 115) ORDER BY s.student_id, c.course_id;
  
  
  