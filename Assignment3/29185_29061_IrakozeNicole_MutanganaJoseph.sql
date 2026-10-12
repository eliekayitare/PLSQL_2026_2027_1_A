-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: PL/SQL Fundamentals
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ============================================================


-- ===========================================
-- Section A:Recap of Previous Chapters
-- TASK A1: Sql query to return students with average score greater than 85
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*

on this task A1 we use select to filter the columns we want sql to return 
we use agrregate fuctions such as count() to count the total graded at least that are not null,
Round() to specify number of decimal places after to point,
avg() to calculate the avarega score and final we used Rank() to specify value by rank.
and also we used join to macth result from enlloment table and student table.

*/
---Query---

select s.first_name , s.last_name , count(e.grade)as total_graded ,round(avg(e.score),1)as Average_score , max(e.score)
as highest_score , RANK() over (order by avg(e.score) desc) as Rank
from students s 
JOIN enrollments e on s.student_id = e.student_id 
group by s.first_name , s.last_name 
having count(e.grade)>0 and avg(e.score)>= 85;


-- ===========================================
-- TASK A2: 
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================
/*

In this task TA2, we used set serveroutput on, to make sure that ouptput from query will show up one the screen.

We used declare section to specify variables we will need in implementation.

We used for loop to iterate from course_id that start from 101 and for lopp make sure the course_id will top at course_id as 115.

Inside for we used select queries:
1st query selected courses details from courses table
where the course_id was same as what for loop provided.

2nd query selected total count enrollements of current course_id.

We used Case condition to provide the label for courses based on their rate.

We used If condition to count the number of labels from courses.

we used dbms_output.put_line to print the output on the screen.
*/
set SERVEROUTPUT ON;

declare
v_courseCode courses.course_code%type;
v_courseName courses.course_name%type;
v_credit courses.credits%type;
v_enrolled number ;

v_rate number ;
v_max_students courses.max_students%type;
v_label varchar(50);
v_latter VARCHAR2(1);
count_L number :=0;
count_H number :=0;
count_M number :=0;

begin
for c_id in 101..115 loop

select course_code , course_name , credits , max_students into
v_coursecode ,v_coursename,v_credit,v_max_students
from courses where course_id=c_id;

select count(*) into v_enrolled from enrollments where course_id = c_id ;

v_rate := (v_enrolled/v_max_students)*100;

case
when v_rate >=50 then 
v_label := 'High Demand';
v_latter := 'H';

when v_rate >=20 then 
v_label := 'Moderate Demand';
v_latter := 'M';

else
v_label := 'Low Demand';
v_latter := 'L';

end case;

if v_latter = 'H' then 
count_H := count_H+1;
ELSIF v_latter = 'M' then 
count_M := count_M+1;
ELSIF v_latter = 'L' then 
count_L := count_L+1;
end if;

dbms_output.put_line( ' | Course Code: ' || v_courseCode
|| ' | Course Name: ' || v_courseName 
|| ' | Credits: ' || v_credit
|| ' | Max Students: ' || v_max_students
|| ' | Enrolled Student: ' || v_enrolled
|| ' | Rate: ' || v_rate || '%'
|| ' | Label: '|| v_label);

end loop;

dbms_output.put_line('High Demand : ' || count_H);
dbms_output.put_line('Moderate Demand : ' || count_M);
dbms_output.put_line('Low Demand : ' || count_L);

end;
/


-- ===========================================
-- Section B: Implicit Cursors
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
in this task B1 we were supposed to updates the enrollment status to 'Completed' so we did the 
update query to make status 'complete ' and we used SQL%FOUND to check if any rows were updated 
and also for displaying the affected rows we use SQL%ROWCOUNT and finaly
we use ROLLBACK to undo the changes made by update statement
*/


set serveroutput on;

begin

UPDATE enrollments SET status='Completed'
where course_id in (select course_id from courses c  
where c.department='Mathematics');


if sql%found then
dbms_output.put_line(sql%rowcount || ' rows affected');
ROLLBACK;

dbms_output.put_line('changes rolled back');

ELSE

dbms_output.put_line('no Lows affected');

end if;
end ;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
In this task B2, we used data manipulation language command to delete the student_id and course_id enrollments table, but we used two different pairs of student_id and course_id,

pair one student_id = 1050 and course_id = 999, and pair two student_id = 1050 and course_id = 105.
The sql%notfound was used to check weather the query or data was not found from the table then it notified us through dbms_output.put_line() that enrollment. then the rollback helped to uncommit the changes.

SQL%ISOPEN always returns FALSE because the implicit cursor is managed by Oracle and is closed automatically after the SQL statement finishes. It is not like explicit cursors, we cannot manually open or close it.
*/

SET SERVEROUTPUT ON ;

declare 
v_student_id number := 1050;
v_course_id number := 105; 

begin
delete from enrollments where course_id = v_course_id and 
student_id = v_student_id;

if sql%notfound then
dbms_output.put_line('no enrollement  found for student ' || v_student_id ||
' in course '
 ||  v_course_id );

else

dbms_output.put_line('Enrollment removed');

END IF;

ROLLBACK;


end;
/

--B2

SET SERVEROUTPUT ON ;

declare 
v_student_id number := 1050;
v_course_id number := 999;

begin
delete from enrollments where course_id = v_course_id and 
student_id = v_student_id;

if sql%notfound then
dbms_output.put_line('no enrollement  found for student ' || v_student_id ||
' in course '
 ||  v_course_id );

else

dbms_output.put_line('Enrollment removed');

END IF;

ROLLBACK;


end;
/

-- ===========================================
-- Section C: Explicit Cursors and Cursor Attributes 
-- TASK C1: OPEN, FETCH, CLOSE with %ROWTYPE
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
This query retrieves students enrolled on September 1, 2024,ordered by GPA from highest to lowest.
It uses an explicit cursor and `%ROWTYPE` to fetch and store student records, then 
calculates the total number of students and their average GPA.

*/

set SERVEROUTPUT on;

declare
cursor student_cursor is select student_id, first_name || ' ' || last_name as fullname,email, gpa
from students where enrollment_date = date '2024-09-01' order by gpa desc;

v_student student_cursor%rowtype;
v_count number :=0;
v_total number :=0;
v_avg number;

begin

open student_cursor;


loop
fetch student_cursor into v_student;
v_count :=v_count +1;
dbms_output.put_line(v_count || '. '|| v_student.fullname|| ' (' || v_student.student_id||') ' || v_student.email || '| GPA: '||v_student.gpa);
v_total := v_total + v_student.gpa;

exit when student_cursor%notfound;
end loop;
close student_cursor;

v_avg := v_total/v_count;
dbms_output.put_line('TotaL Students: ' || v_count);
dbms_output.put_line('Average GPA: ' || to_char(v_avg, 'fm99.00'));



end;
/


-- ===========================================
-- TASK C2: Cursor Attributes.
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================
/*
This query retrieves employees ordered by salary from highest to lowest and displays 
the top five earners. It uses `%ISOPEN` to check the cursor state and `%ROWCOUNT` 
to number fetched employees and control the loop.

*/


set SERVEROUTPUT on;

declare

cursor employee_cursor is select * from employees order by salary desc;
v_emp employee_cursor%rowtype;

begin

if employee_cursor%isopen then
dbms_output.put_line('Cursor is open');
else
dbms_output.put_line('Cursor is closed');
end if;

open employee_cursor;
if employee_cursor%isopen then
dbms_output.put_line('Cursor is open');
else
dbms_output.put_line('Cursor is closed');
end if;

loop

fetch employee_cursor into v_emp;
dbms_output.put_line(v_emp.first_name ||' ' ||v_emp.last_name || ' ' || v_emp.salary);

exit when employee_cursor%rowcount =5;
end loop;
dbms_output.put_line(employee_cursor%ROWCOUNT ||' Rows');
close employee_cursor;

if employee_cursor%isopen then
dbms_output.put_line('Cursor is open');
else
dbms_output.put_line('Cursor is closed');
end if;

end;
/

-- ===========================================
-- Section D: Cursor FOR Loops and Cursors with Parameters  
-- TASK D1: Course Roster
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*

*/



-- ===========================================
-- TASK D2: Staff Above Their Department Average 
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*

*/