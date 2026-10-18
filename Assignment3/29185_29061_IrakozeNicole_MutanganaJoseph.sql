-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: PL/SQL Fundamentals
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ============================================================


-- ===========================================
-- Section A:Recap of Previous Chapters
-- TASK A1: Sql query to return students with average score greater than 85
-- Student1: Irakoze Nicole Promesse | ID: 29185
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
-- Student1: Irakoze Nicole Promesse | ID: 29185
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

---Query---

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
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
in this task B1 we were supposed to updates the enrollment status to 'Completed' so we did the 
update query to make status 'complete ' and we used SQL%FOUND to check if any rows were updated 
and also for displaying the affected rows we use SQL%ROWCOUNT and finaly
we use ROLLBACK to undo the changes made by update statement
*/

---Query---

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
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
In this task B2, we used data manipulation language command to delete the student_id and course_id enrollments table, but we used two different pairs of student_id and course_id,

pair one student_id = 1050 and course_id = 999, and pair two student_id = 1050 and course_id = 105.
The sql%notfound was used to check weather the query or data was not found from the table then it notified us through dbms_output.put_line() that enrollment. then the rollback helped to uncommit the changes.

SQL%ISOPEN always returns FALSE because the implicit cursor is managed by Oracle and is closed automatically after the SQL statement finishes. It is not like explicit cursors, we cannot manually open or close it.
*/

---Query---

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
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
This query retrieves students enrolled on September 1, 2024,ordered by GPA from highest to lowest.
It uses an explicit cursor and `%ROWTYPE` to fetch and store student records, then 
calculates the total number of students and their average GPA.

*/
---Query---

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
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================
/*
This query retrieves employees ordered by salary from highest to lowest and displays 
the top five earners. It uses `%ISOPEN` to check the cursor state and `%ROWCOUNT` 
to number fetched employees and control the loop.

*/

---Query---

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
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
This query uses a parameterized cursor to retrieve students enrolled in a
specific course and a cursor FOR loop to display their names, scores, and grades.
It calculates the number of students, the number graded, and the average score
for courses 101, 103, and 110.
*/

---Query---
set serveroutput on

declare
cursor stu_cursor(p_course_id number)
is select s.first_name || ' ' ||s.last_name as fullname, e.score, e.grade
from students s 
join enrollments e on e.student_id = s.student_id
join courses c on c.course_id = e.course_id
where c.course_id = p_course_id;

v_total_students number :=0;
v_total_score number :=0;
v_number_graded number :=0;
v_average_score number :=0;



begin

for course_rec in (select course_id, course_name from courses where course_id in(101,103,110)) loop
dbms_output.put_line(' ');
dbms_output.put_line('==================================');
dbms_output.put_line(course_rec.course_name);
dbms_output.put_line('==================================');

v_total_students := 0;
v_total_score :=0;
v_number_graded :=0;
v_average_score :=0;
for student_rec in stu_cursor(course_rec.course_id) loop

v_total_students := v_total_students +1;

if student_rec.grade is not null then
v_number_graded := v_number_graded + 1;
end if;

if student_rec.score is null then
dbms_output.put_line(student_rec.fullname||': Not Graded');
else
dbms_output.put_line(student_rec.fullname|| ' | Score: '||student_rec.score);
v_total_score :=v_total_score + student_rec.score;
end if;

end loop;
v_average_score :=v_total_score / v_total_students;
if v_total_students = 0 then
dbms_output.put_line('No students enrolled');
end if;
dbms_output.put_line(' ');
dbms_output.put_line('Number of Students: '||v_total_students);
dbms_output.put_line('Number of graded: '||v_number_graded);
dbms_output.put_line('Average Score: '||v_average_score);
end loop;

end;
/

---Query---

-- ===========================================
-- TASK D2: Staff Above Their Department Average 
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
This query uses an outer cursor FOR loop to process departments and calculate
their average salaries. A second parameterized cursor retrieves employees earning
above their department's average and calculates how much their salaries exceed
the average, while counting the employees listed.
*/


set serveroutput on

declare
cursor department_cursor is select d.department_id, d.department_name, avg(e.salary) as average_salary
from departments d 
join employees e on d.department_name = e.department
group by d.department_id,d.department_name;

cursor employee_cursor(p_department varchar2, p_min_salary number) is
select first_name || ' ' ||last_name as full_name, salary from employees  where
salary > p_min_salary and department = p_department;

v_how_far number;
v_total_employees number :=0;
v_has_staff boolean :=false;

begin

for dep in department_cursor loop

dbms_output.put_line('');
dbms_output.put_line('=========================================');
dbms_output.put_line(dep.department_name || ' Average salary: ' || to_char(dep.average_salary, 'FM999,999.00'));
dbms_output.put_line('=========================================');
dbms_output.put_line('');

for emp in employee_cursor(dep.department_name, dep.average_salary) loop
v_has_staff :=true;
v_total_employees := v_total_employees + 1;
v_how_far := emp.salary - dep.average_salary;
dbms_output.put_line(rpad(emp.full_name,18) || rpad('| Salary: Rwf '|| to_char(emp.salary, 'FM999,999.00'),22) || rpad(' | How far above the average: Rwf ' || to_char(v_how_far, 'FM999,999.00'),300));
end loop;

if not v_has_staff then
dbms_output.put_line('No staff for '||dep.department_name);
end if;
end loop;
dbms_output.put_line('');
dbms_output.put_line('Total Employees across all departments: '||v_total_employees);
end;
/



-- ===========================================
-- Section E: Cursor Variables
-- TASK E: One Cursor, Three Reports
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
In this task we used the variables as specfied, such as variable of sys_ref_cursor to create the reference cursor
, and v_report to holr what kind of report cursor will hold. 
then we used if/else condion to check for valid report and open cursor to hold the query that performs the logic 
to display the report.

We used the %rowcount to show the total number of rows fetched.

And we used the loop to iterate through the cursor so that it displays the result based on report selected
We also used the dbms_output.put_line() function to display the outout to the screen.

and finaly we closed the cursor.
*/

---Query---
set serveroutput on

declare

rc SYS_REFCURSOR;
v_student_id number;
v_full_name varchar2(100);
v_gpa number;
v_enrollment_date date;
v_report VARCHAR2(20) :='HONOURS';


begin

if v_report = 'HONOURS' then
open rc for select student_id, first_name || ' ' ||last_name as fullname, gpa, enrollment_date
from students where gpa >= 3.7 ORDER BY GPA DESC;
dbms_output.put_line('=================== HONOURS ====================');
dbms_output.put_line(' ');

elsif v_report = 'PROBATION' then

open rc for select student_id, first_name || ' ' ||last_name as fullname, gpa, enrollment_date
from students where gpa < 3 ORDER BY GPA ASC;
dbms_output.put_line('=================== PROBATION ====================');
dbms_output.put_line(' ');

elsif v_report = 'NEW INTAKE' then
open rc for select student_id, first_name || ' ' ||last_name as fullname, gpa, enrollment_date
from students where enrollment_date >= date'2024-09-01' ORDER BY enrollment_date DESC;
dbms_output.put_line('=================== NEW INTAKE ====================');
dbms_output.put_line(' ');

end if;

IF v_report IN ('HONOURS', 'PROBATION', 'NEW INTAKE') THEN
loop
fetch rc into v_student_id, v_full_name, v_gpa, v_enrollment_date;
exit when rc%notfound;
dbms_output.put_line(v_student_id ||' | Fullname: ' || rpad(v_full_name,18) || ' | Gpa: ' || rpad(v_gpa,5) ||' | Enrollment_date: ' ||v_enrollment_date) ;
end loop;
dbms_output.put_line(rc%rowcount||' rows returned');
close rc;
else 
dbms_output.put_line('Unknown report type');
end if;

end;
/

-- ===========================================
-- Section F: FOR UPDATE and WHERE CURRENT OF
-- TASK F: Score Curve for Introduction to Programming
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*
In this task, based what we were asked, we created cursor to get student ID , score and grade 
from enrollments table where those rows matches the given course id of 101.

We declare cursod for upodate score, grade, so that we get notified when somene else is updating same rows as our cursor.

To be able to keep track of orginal values before update,we used different variables to old old values, and other variables
to hold new values.

FOR UPDATE locks the selected rows to prevent others from changing them
while we work on them. Locks are released after COMMIT or ROLLBACK.
*/

---Query---

set SERVEROUTPUT on
declare

cursor c_update is select student_id , score , grade from enrollments
where score < 80 and course_id = 101
for update of score,grade;

old_score number;
old_grade varchar2(1);
new_score number;
new_grade varchar2(1);
v_count NUMBER := 0;

begin

for rw in c_update loop
old_score := rw.score;
old_grade :=rw.grade;

new_score := LEAST(old_score + 3, 100);

IF new_score >= 90 THEN
    new_grade := 'A';
ELSIF new_score >= 80 THEN
    new_grade := 'B';
ELSIF new_score >= 70 THEN
    new_grade := 'C';
ELSIF new_score >= 60 THEN
    new_grade := 'D';
ELSE
    new_grade := 'F';
END IF;

update enrollments
set score = new_score, 
    grade = new_grade
where current of c_update;



dbms_output.put_line('Student '||rw.student_id || ' '||rpad(old_score,4) || ' ('||old_grade||') -> '||rpad(new_score,4) || ' ('||new_grade||')');
v_count := v_count + 1;
end loop;

dbms_output.put_line(v_count ||' Enrollments curved ');
ROLLBACK;
end;
/


-- ===========================================
-- Section G: Combined Challenge
-- TASK G: Computer Science Course Performance Report
-- Student1: Irakoze Nicole Promesse | ID: 29185
-- Student2: Mutangana Joseph | ID: 29061
-- ===========================================

/*

We used the two cursors in this task, one to get thedepartment name and other with parameter
to help us make reposrt of each course under the department name
We also used loops to help us calculate the statistics without using 
aggreagte functions, such as avg(), count(),... to update number of enrolled students, 
Totalscore score or total below.
We rested the values at the top of each course before it is processed, so the statisctic remain 
consistency on each course.

*/

---Query---

SET SERVEROUTPUT ON;

DECLARE
CURSOR dep_cursor IS
SELECT *
FROM courses
WHERE department = 'Computer Science'
ORDER BY course_id ASC;

CURSOR c_cursor(p_course_id NUMBER) IS
SELECT student_id, score, grade
FROM enrollments
WHERE course_id = p_course_id;

v_dep dep_cursor%ROWTYPE;
v_label VARCHAR2(100);
enrolled NUMBER;
count_graded NUMBER;
count_scores NUMBER;
total_score NUMBER;
min_score NUMBER;
max_score NUMBER;
avg_score NUMBER;
below_avg NUMBER;
total_below_avg NUMBER := 0;
high_avg NUMBER;
high_avg_c_name VARCHAR2(100);
v_courses_processed NUMBER := 0;

BEGIN
    OPEN dep_cursor;

    LOOP
        FETCH dep_cursor INTO v_dep;
        EXIT WHEN dep_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        
        enrolled := 0;
        count_graded := 0;
        count_scores := 0;
        total_score := 0;
        min_score := NULL;
        max_score := NULL;
        avg_score := NULL;
        below_avg := 0;
        v_label := 'No results yet';

        
        FOR c_row IN c_cursor(v_dep.course_id) LOOP
            enrolled := enrolled + 1;

            IF c_row.grade IS NOT NULL THEN
                count_graded := count_graded + 1;
            END IF;

            IF c_row.score IS NOT NULL THEN
                total_score := total_score + c_row.score;
                count_scores := count_scores + 1;

                IF min_score IS NULL OR c_row.score < min_score THEN
                    min_score := c_row.score;
                END IF;

                IF max_score IS NULL OR c_row.score > max_score THEN
                    max_score := c_row.score;
                END IF;
            END IF;
        END LOOP;

        
        IF count_scores > 0 THEN
            avg_score := total_score / count_scores;

            CASE
                WHEN avg_score >= 85 THEN
                    v_label := 'Strong';

                WHEN avg_score >= 75 THEN
                    v_label := 'Satisfactory';

                ELSE
                    v_label := 'Needs Attention';
            END CASE;

            
            FOR score_rc IN c_cursor(v_dep.course_id) LOOP
                IF score_rc.score IS NOT NULL
                   AND score_rc.score < avg_score THEN
                    below_avg := below_avg + 1;
                END IF;
            END LOOP;

           
            total_below_avg := total_below_avg + below_avg;

            
            IF high_avg IS NULL OR avg_score > high_avg THEN
                high_avg := avg_score;
                high_avg_c_name := v_dep.course_name;
            END IF;
        END IF;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE(
            '================ ' || v_dep.course_name || ' ================'
        );
        DBMS_OUTPUT.PUT_LINE('Course Code: ' || v_dep.course_id);
        DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_dep.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_dep.instructor);
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled vs Maximum: ' || enrolled || ' / ' || v_dep.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number Graded: ' || count_graded);
        DBMS_OUTPUT.PUT_LINE('Minimum Score: ' || min_score);
        DBMS_OUTPUT.PUT_LINE('Maximum Score: ' || max_score);

        IF avg_score IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE(
                'Average Score: ' || TO_CHAR(avg_score, 'FM999990.00')
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average Score: No results yet');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
        DBMS_OUTPUT.PUT_LINE('Students Below Average: ' || below_avg);
        DBMS_OUTPUT.PUT_LINE('--- Students Below the Average ---');

        IF avg_score IS NOT NULL THEN
            FOR st_rc IN (
                SELECT s.first_name || ' ' || s.last_name AS full_name
                FROM students s
                JOIN enrollments e
                    ON e.student_id = s.student_id
                WHERE e.course_id = v_dep.course_id
                  AND e.score IS NOT NULL
                  AND e.score < avg_score
            ) LOOP
                DBMS_OUTPUT.PUT_LINE(st_rc.full_name);
            END LOOP;
        ELSE
            DBMS_OUTPUT.PUT_LINE('No graded scores available.');
        END IF;

    END LOOP;

    CLOSE dep_cursor;

    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== Summary ==========');
    DBMS_OUTPUT.PUT_LINE('Courses Processed: ' || v_courses_processed);
    DBMS_OUTPUT.PUT_LINE(
        'Total Students Below Average: ' || total_below_avg
    );

    IF high_avg IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest Average: ' || TO_CHAR(high_avg, 'FM999990.00')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Course With Highest Average: ' || high_avg_c_name
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No courses have graded scores.');
    END IF;

END;
/
