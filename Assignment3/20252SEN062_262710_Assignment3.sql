---Names:Gashemeza James 20252SEN062
------Dushimimana Gisele 2262710
-----course_code&Name: INSY 8311 – Database Development with PL/SQL
------Assignment3:Cursors and Advanced Data Processing (Group Assignment) 





---sectionA:recap of previous
select s.first_name,s.last_name,count(e.course_id)as graded_courses,round
(avg(e.score),1) as avg_score,max(e.score) as highest_score,
 RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
 from students s  join enrollments e on s.student_id=e.
 student_id where e.score is not null  group by s.first_name,s.last_name,e.score,e.course_id
 having e.score>=85 and e.course_id>=1 order by student_rank;
 
 --A2:
 set serveroutput on;
declare
v_course_code courses.course_code%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;
v_course_id courses.course_id%type;
v_enrolled number;
v_fill_rate   NUMBER;
v_demand      VARCHAR2(30);
v_low_count      NUMBER := 0;
v_moderate_count NUMBER := 0;
v_high_count     NUMBER := 0;
begin
for j in 101..115 loop 
select course_code,credits,max_students,course_id into v_course_code,v_credits,
v_max_students,v_course_id from courses where course_id=j;

select count(*) into v_enrolled from enrollments where course_id=j;
IF v_max_students > 0 THEN
 v_fill_rate := ROUND(v_enrolled / v_max_students * 100, 1);
ELSE
v_fill_rate := 0;
END IF;
case
when v_fill_rate<20 then
v_demand:='low demand';
when v_fill_rate>=20and v_fill_rate<50 then
v_demand:='Moderate Demand';
else
v_demand:='High Demand';
end case;
if v_demand='low demand' then
v_low_count:=v_low_count+1;
elsif v_demand='moderate demand' then
v_moderate_count:=v_moderate_count+1;
else
v_high_count:=v_high_count+1;
end if;


dbms_output.put_line(v_course_code);
dbms_output.put_line(v_credits);
dbms_output.put_line(v_course_id);
dbms_output.put_line(v_enrolled);
dbms_output.put_line(v_fill_rate||'%');
dbms_output.put_line(v_demand);
dbms_output.put_line('////////////');
end loop;
dbms_output.put_line('xxxxx...summary...xxxxx');
dbms_output.put_line(v_low_count);
dbms_output.put_line(v_moderate_count);
dbms_output.put_line(v_high_count);
end;
/

--SECTION B: Implicit cursor
--B1:
begin 
update enrollments set status='complete' where score is not null
and course_id in( select course_id from courses where department='Mathematics');
if sql%found then
dbms_output.put_line(sql%rowcount  || ' X enrollment(s) marked as Completed ' );
else
dbms_output.put_line(sql%rowcount|| 'No enrollments updated');
end if;
rollback;
dbms_output.put_line('changes roll back');
end;
/

--B2
declare
v_student_id enrollments.student_id%type:=1050;
v_course_id enrollments.course_id%type:=105;
begin
delete from enrollments where student_id=v_student_id and course_id=
v_course_id;
if sql%notfound then
dbms_output.put_line(sql%rowcount||' No enrollment found for student X in course Y');
else
dbms_output.put_line(sql%rowcount||' Enrollment removed');
end if;
rollback;
end;
/

------SECTION D:explicit cursor and cursor attributes
--C1:

set serverout on;
declare
v_d number:=0;
v_stud students%rowtype;
cursor v_stud_cursor is select *  from students where
enrollment_date=date'2024-09-01' order by gpa desc;
begin
open v_stud_cursor;
loop
fetch v_stud_cursor into v_stud ;
v_d:=v_d+1;
dbms_output.put_line(v_d ||'.' ||v_stud.first_name ||' '
||v_stud.last_name ||' ('||v_stud.student_id||') | '|| v_stud.email||' | '|| 
v_stud.gpa );
exit when v_stud_cursor%notfound;
end loop;
close v_stud_cursor;
end;
/


--C2:
set serveroutput on;
declare
 cursor employee_cursor is select* from employees order by salary desc;
 v_cursor employees%rowtype;
 begin
   IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open before opening.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed before opening.');
    END IF;
 open employee_cursor;
  IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after opening.');
        end if;
 loop
  exit when employee_cursor%rowcount>=5;
 fetch employee_cursor into v_cursor;
 exit when employee_cursor%notfound;
dbms_output.put_line(employee_cursor%rowcount ||'.'||v_cursor.first_name ||' '||v_cursor.last_name
 ||' '||'salary:'|| v_cursor.salary);
end loop;
 dbms_output.put_line(employee_cursor%rowcount);
close employee_cursor;
  IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after closing.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed after closing.');
    END IF;
end;
/

--SECTION D:
set serveroutput on;
declare
cursor student_cursor(p_course_id number)is select s.first_name||' '||s.last_name
as full_name, e.score,
e.grade from students s join enrollments e on e.student_id=s.student_id join courses c on
 c.course_id=e.course_id where e.course_id=p_course_id order by e.score desc nulls last ;

 v_course_name courses.course_name%TYPE;

    v_total_students NUMBER;
    v_graded_students NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    
FOR c IN (
SELECT course_id, course_name
FROM courses
WHERE course_id IN (101, 103, 110)
ORDER BY course_id)LOOP

v_total_students := 0;
v_graded_students := 0;
v_total_score := 0;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_name);
        dbms_output.put_line('course_id='||c.course_id);
        DBMS_OUTPUT.PUT_LINE('------------------------------');


        FOR s IN student_cursor(c.course_id)
        LOOP
            v_total_students := v_total_students + 1;

            IF s.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    s.full_name || ' | Not graded | Grade: ' ||
                    NVL(s.grade, 'N/A')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    s.full_name || ' | Score: ' ||
                    s.score || ' | Grade: ' ||
                    NVL(s.grade, 'N/A')
                );

                v_graded_students := v_graded_students + 1;
                v_total_score := v_total_score + s.score;
            END IF;
        END LOOP;

        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
DBMS_OUTPUT.PUT_LINE(
 'Number of students: ' || v_total_students
);

DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_students);

 IF v_graded_students > 0 THEN
v_average_score :=v_total_score / v_graded_students;

DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average_score, 2)); 
ELSE
 DBMS_OUTPUT.PUT_LINE('Average score: No graded scores' );
END IF;
END IF;
END LOOP;
END;
/

--D2

SET SERVEROUTPUT ON;

declare
CURSOR employee_cursor(
        p_department VARCHAR2,
        p_min_salary NUMBER
    ) IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary;

    v_avg_salary NUMBER;
    v_count NUMBER := 0;
    v_staff_count NUMBER;

BEGIN
       FOR d IN (SELECT department_name FROM departments)
    LOOP
        SELECT AVG(salary), COUNT(*)
        INTO v_avg_salary, v_staff_count
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
      fOR e IN employee_cursor(d.department_name, v_avg_salary)
            LOOP
    DBMS_OUTPUT.PUT_LINE( e.first_name || ' ' || e.last_name ||
     ' | Salary: ' || e.salary || ' | Above average by: ' ||
     ROUND(e.salary - v_avg_salary, 2));

     v_count := v_count + 1;
            END LOOP;
        END IF;

        DBMS_OUTPUT.PUT_LINE('xxxxxxvvvvxxxxxx');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_count);
END;
/

--SECTION E:Cursor Variables
----E1
set serveroutput on;
declare
students_cursor sys_refcursor;
v_report varchar2(200):='HONOURS'; 
v_cursor students%rowtype;

begin
if v_report='HONOURS' then
open students_cursor for
select * from students where gpa>=3.7  order by gpa desc ;
elsif v_report='PROBATION' then
open students_cursor for
select *from students where gpa<3.0  order by gpa desc;
elsif v_report='New intake' then
open students_cursor for
select *from students
where enrollment_date=date'2024-09-01' order by enrollment_date desc ;
else
dbms_output.put_line('Unknown report type');
end if;
loop
fetch students_cursor into v_cursor;
exit when students_cursor%notfound;
dbms_output.put_line(v_cursor.first_name||' '||v_cursor.last_name);
dbms_output.put_line(v_cursor.gpa);
dbms_output.put_line(v_cursor.enrollment_date);
end loop;
dbms_output.put_line('students_cursor%rowcount');
close students_cursor;
end;
/
---SECTION F:FOR UPDATE and WHERE CURRENT OF 

--F1
SET SERVEROUTPUT ON;

DECLARE
    CURSOR enrollment_cursor IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score < 80
          AND score IS NOT NULL
        FOR UPDATE OF score, grade;

    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_count NUMBER := 0;

BEGIN
    FOR e IN enrollment_cursor
    LOOP
                v_new_score := LEAST(e.score + 3, 100);

                v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

                UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF enrollment_cursor;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || e.student_id || ': ' ||
            e.score || ' (' || e.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')'
        );

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

        ROLLBACK;
END;
/

----SECTION G:Combine Challenge

SET SERVEROUTPUT ON;

DECLARE
       CURSOR course_cursor IS
        SELECT *
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code ASC;

    v_course courses%ROWTYPE;

        CURSOR student_cursor(p_course_id NUMBER) IS
        SELECT s.first_name, s.last_name, e.score
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_sum NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;
    v_label VARCHAR2(30);

    v_courses_processed NUMBER := 0;
    v_below_count NUMBER := 0;

    v_highest_average NUMBER := NULL;
    v_highest_course VARCHAR2(100);

BEGIN
      OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

               v_enrolled := 0;
        v_graded := 0;
        v_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;

               FOR s IN student_cursor(v_course.course_id)
        LOOP
            v_enrolled := v_enrolled + 1;

            IF s.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + s.score;

                IF v_min_score IS NULL
                   OR s.score < v_min_score THEN
                    v_min_score := s.score;
                END IF;

                IF v_max_score IS NULL
                   OR s.score > v_max_score THEN
                    v_max_score := s.score;
                END IF;
            END IF;
        END LOOP;

               IF v_graded > 0 THEN
            v_average := v_sum / v_graded;
        ELSE
            v_average := NULL;
        END IF;

        
        v_label :=
            CASE
                WHEN v_graded = 0 THEN 'No results yet'
                WHEN v_average >= 85 THEN 'Strong'
                WHEN v_average >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;

        
        DBMS_OUTPUT.PUT_LINE(CHR(10) || '==============================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled ||
            ' / ' || v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Minimum score: ' || NVL(TO_CHAR(v_min_score), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Maximum score: ' || NVL(TO_CHAR(v_max_score), 'N/A')
        );

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || ROUND(v_average, 2)
            );

                IF v_highest_average IS NULL
               OR v_average > v_highest_average THEN
                v_highest_average := v_average;
                v_highest_course := v_course.course_code ||
                                    ' - ' || v_course.course_name;
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);
        DBMS_OUTPUT.PUT_LINE('Students below course average:');

               IF v_graded > 0 THEN
            FOR s IN student_cursor(v_course.course_id)
            LOOP
                IF s.score IS NOT NULL
                   AND s.score < v_average THEN

                    DBMS_OUTPUT.PUT_LINE(
                        s.first_name || ' ' || s.last_name ||
                        ' - Score: ' || s.score
                    );

                    v_below_count := v_below_count + 1;
                END IF;
            END LOOP;
        END IF;

    END LOOP;

        CLOSE course_cursor;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== FINAL SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || v_courses_processed
    );

    IF v_highest_average IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average course: ' || v_highest_course
        );
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' || ROUND(v_highest_average, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No graded scores available');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students: ' || v_below_count
    );

END;
/







