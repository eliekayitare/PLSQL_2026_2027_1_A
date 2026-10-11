-- Section A: Recap of Previous Chapters 
-- =========================================== 
-- TASK A1: Plain SQL query (no PL/SQL) 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- ============================================
set serveroutput on
select 
    s.first_name || ' ' || s.last_name as full_name,
    count(e.course_id) as num_graded_courses,
    round(avg(e.score), 1) as average_score,
    max(e.score) as highest_score,
    rank() over (order by avg(e.score) desc) as score_rank
from students s

join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank;

-- =========================================== 
-- TASK A2: PL/SQL Fundamentals (no cursors). 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare
   v_max courses.max_students%type;
   v_credits courses.credits%type;
   v_code courses.course_code%type;
   v_enrolled number := 0;
   v_fill_rate number := 0;
   v_label varchar2(30);
   
   v_mod_count number := 0;
   v_low_count number := 0;
   v_high_count number := 0;

begin

   for i in 101..115 loop
      begin
         select course_code, credits, max_students
           into v_code, v_credits, v_max
           from courses
          where course_id = i;
          
         select count(*)
           into v_enrolled
           from enrollments
          where course_id = i;
          
         if v_max > 0 then
            v_fill_rate := round((v_enrolled / v_max) * 100, 1);
         else
            v_fill_rate := 0;
         end if;
         
         v_label := case 
                       when v_fill_rate < 20 then 'Low Demand'
                       when v_fill_rate < 50 then 'Moderate Demand'
                       else 'High Demand'
                    end;
                    
         if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
         elsif v_label = 'Moderate Demand' then
            v_mod_count := v_mod_count + 1;
         else
            v_high_count := v_high_count + 1;
         end if;
         
         dbms_output.put_line(v_code || ' | credits: ' || v_credits || ' | enrolled: ' || v_enrolled || ' | fill rate: ' || v_fill_rate || '% | ' || v_label);
      exception
         when no_data_found then
            null; -- skips missing course ids quietly
      end;
   end loop;
   
   dbms_output.put_line('------------------------');
   dbms_output.put_line('low demand count: ' || v_low_count);
   dbms_output.put_line('moderate demand count: ' || v_mod_count);
   dbms_output.put_line('high demand count: ' || v_high_count);

end;
/

--Section B: Implicit Cursors. 
-- =========================================== 
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND. 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
begin
   update enrollments
      set status = 'Completed'
    where score is not null
      and course_id in (select course_id from courses where department = 'Mathematics');
      
   if sql%found then
      dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
   else
      dbms_output.put_line('No enrollments updated');
   end if;
   
   rollback;
   dbms_output.put_line('Changes rolled back');
end;
/

Output: 

--B2. SQL%NOTFOUND. 
-- =========================================== 
-- TASK B2:SQL%NOTFOUND. . 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare
   v_student_id number := 1050;
   v_course_id number := 999; -- (swap to 105 for the second run)
begin
   delete from enrollments
    where student_id = v_student_id
      and course_id = v_course_id;
      
   if sql%notfound then
      dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
   else
      dbms_output.put_line('Enrollment removed');
   end if;
   
   rollback;
end;
/

--Section C: Explicit Cursors and Cursor Attributes. 
-- =========================================== 
-- TASK C1: OPEN, FETCH, CLOSE, and %ROWTYPE. 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare 

cursor student_info is 
select student_id, first_name || ' ' || last_name AS full_name, email, gpa 
from students
where enrollment_date= date '2024-09-01'
order by gpa desc;

v_student_rec student_info%rowtype;

v_student_total number:=0;
v_sum_gpa number:=0;
v_avg_gpa number:=0;

begin 

open student_info;
loop 
fetch student_info into v_student_rec;
exit when student_info%NOTFOUND;

   v_student_total := v_student_total + 1;
   v_sum_gpa       := v_sum_gpa + v_student_rec.gpa;

   DBMS_OUTPUT.PUT_LINE(
      v_student_total || '. ' || 
      v_student_rec.full_name || ' (' || 
      v_student_rec.student_id || ') | ' || 
      v_student_rec.email || ' | gpa ' || 
      v_student_rec.gpa );
         
end loop;
close student_info;
end;
/
-- =========================================== 
-- TASK C2: PL/SQL Fundamentals (no cursors). 
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare

set serveroutput on
   cursor emp_cur is
      select first_name || ' ' || last_name as full_name, salary
        from employees
       order by salary desc;
       
   v_emp emp_cur%rowtype;

begin

   dbms_output.put_line('is open before: ' || case when emp_cur%isopen then 'true' else 'false' end);
   open emp_cur;
   dbms_output.put_line('is open after open: ' || case when emp_cur%isopen then 'true' else 'false' end);

   loop
      fetch emp_cur into v_emp;
      exit when emp_cur%notfound or emp_cur%rowcount > 5;
      dbms_output.put_line(emp_cur%rowcount || '. ' || v_emp.full_name || ' - $' || v_emp.salary);
   end loop;
   dbms_output.put_line('final rowcount: ' || emp_cur%rowcount);
   close emp_cur;
   dbms_output.put_line('is open after close: ' || case when emp_cur%isopen then 'true' else 'false' end);
end;
/
--Section D: Cursor FOR Loops and Cursors with Parameters
-- =========================================== 
-- TASK D1: Course Roster.
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare
   cursor c_roster(p_course_id number) is
   select s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
      from students s join enrollments e on s.student_id = e.student_id
      where e.course_id = p_course_id
      order by e.score desc nulls last;
begin
   for c in (select course_id, course_name from courses where course_id in (101, 103, 110)) loop
      dbms_output.put_line('=== ' || c.course_name || ' ===');
      
      declare
         v_cnt number; 
         v_grd number; 
         v_avg number;
      begin
         select count(*), count(score), avg(score) 
         into v_cnt, v_grd, v_avg
         from enrollments 
         where course_id = c.course_id;
         
         if v_cnt = 0 then
            dbms_output.put_line('no students enrolled');
         else
            for r in c_roster(c.course_id) loop
               dbms_output.put_line(r.full_name || ' | score: ' || nvl(to_char(r.score), 'not graded') || ' | grade: ' || r.grade);
            end loop;
            dbms_output.put_line('total: ' || v_cnt || ' | graded: ' || v_grd || ' | avg: ' || round(v_avg, 1));
         end if;
      end;
      
      dbms_output.put_line(chr(10));
   end loop;
end;
/ 
-- =========================================== 
-- TASK D2: Staff Above Their Department Average using cursor FOR LOOP
-- Merveille Kabisuba Sekya || 27849
-- Benitha Uwituze Rutagengwa || 20253SEN054
-- =========================================== 
set serveroutput on
declare
   v_avg number;
   v_tot number := 0;
   
   cursor c_emp(p_dept varchar2, p_min number) is
      select first_name || ' ' || last_name as full_name, salary
      from employees 
      where department = p_dept and salary > p_min;
begin
   for d in (select department_name from departments) loop
      dbms_output.put_line('dept: ' || d.department_name);
      
      select avg(salary) into v_avg 
      from employees 
      where department = d.department_name;
      
      if v_avg is null then
         dbms_output.put_line('no staff in this department');
      else
         for e in c_emp(d.department_name, v_avg) loop
            dbms_output.put_line(e.full_name || ' | $' || e.salary || ' | +' || round(e.salary - v_avg, 2));
            v_tot := v_tot + 1;
         end loop;
      end if;
      
      dbms_output.put_line('');
   end loop;
   
   dbms_output.put_line('total employees listed: ' || v_tot);
end;
/
-- Section E

-- ===========================================
-- TASK E1: One cursor variable, three reports
-- Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- to test the 4 cases change v_report to HONOURS, PROBATION, NEW_INTAKE and something else
declare
  v_cur    sys_refcursor;
  v_report varchar2(20) := 'HONOURS';
  v_id     students.student_id%type;
  v_name   varchar2(120);
  v_gpa    students.gpa%type;
  v_date   students.enrollment_date%type;
begin
  -- open the same cursor variable for a different query each time
  if v_report = 'HONOURS' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa >= 3.7
      order by gpa desc;
  elsif v_report = 'PROBATION' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where gpa < 3.0
      order by gpa asc;
  elsif v_report = 'NEW_INTAKE' then
    open v_cur for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students
      where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  -- only fetch if a cursor was opened
  if v_cur%isopen then
    -- one common loop for all the reports
    loop
      fetch v_cur into v_id, v_name, v_gpa, v_date;
      exit when v_cur%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' || to_char(v_gpa, 'FM0.0') ||
                           ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cur%rowcount);
    close v_cur;
  end if;
exception
  when others then
    if v_cur%isopen then
      close v_cur;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/

-- Section F

-- ===========================================
-- TASK F1: Score curve with FOR UPDATE and WHERE CURRENT OF
-- Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Merveille Kabisuba Sekya | ID: 27849
-- ===========================================

-- for update locks the rows so nobody else can change them while im curving, locks go away at commit or rollback
declare
  cursor c_curve is
    select enrollment_id, student_id, score, grade
    from enrollments
    where course_id = 101
    and score is not null
    and score < 80
    for update of score, grade;

  v_new_score enrollments.score%type;
  v_new_grade enrollments.grade%type;
  v_count     number := 0;
begin
  for r in c_curve loop
    -- add 3 points but never go above 100
    v_new_score := least(r.score + 3, 100);

    -- grade scale from assignment 2
    v_new_grade := case
                     when v_new_score >= 90 then 'A'
                     when v_new_score >= 80 then 'B'
                     when v_new_score >= 70 then 'C'
                     when v_new_score >= 60 then 'D'
                     else 'F'
                   end;

    -- update the row the cursor is on
    update enrollments
    set score = v_new_score,
        grade = v_new_grade
    where current of c_curve;

    v_count := v_count + 1;
    dbms_output.put_line('Student ' || r.student_id || ': ' || r.score || ' (' || r.grade ||
                         ') -> ' || v_new_score || ' (' || v_new_grade || ')');
  end loop;

  dbms_output.put_line('Enrollments curved: ' || v_count);

  -- commit would have saved the curve for good, rollback puts the old scores back
  rollback;
end;
/

-- Section G

-- ===========================================
-- TASK G1: Computer Science course performance report
-- Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Merveille Kabisuba Sekya | ID: 27849
-- ===========================================

declare
  -- outer explicit cursor for the cs courses
  cursor c_course is
    select course_id, course_code, course_name, instructor, max_students
    from courses
    where department = 'Computer Science'
    order by course_code;

  -- inner cursor with a parameter for the enrollments
  cursor c_enr(p_course_id number) is
    select s.first_name || ' ' || s.last_name as full_name, e.score
    from enrollments e
    join students s on e.student_id = s.student_id
    where e.course_id = p_course_id;

  v_course      c_course%rowtype;
  v_enrolled    number;
  v_graded      number;
  v_min         number;
  v_max         number;
  v_sum         number;
  v_avg         number;
  v_label       varchar2(20);
  v_below       number;
  v_courses     number := 0;
  v_total_below number := 0;
  v_best_avg    number;
  v_best_course courses.course_code%type;
begin
  open c_course;
  loop
    fetch c_course into v_course;
    exit when c_course%notfound;

    v_courses := v_courses + 1;

    -- reset everything for each course
    v_enrolled := 0;
    v_graded := 0;
    v_min := null;
    v_max := null;
    v_sum := 0;
    v_avg := null;
    v_below := 0;

    -- first pass: count, min, max and sum
    for r in c_enr(v_course.course_id) loop
      v_enrolled := v_enrolled + 1;
      if r.score is not null then
        v_graded := v_graded + 1;
        v_sum := v_sum + r.score;
        if v_min is null or r.score < v_min then
          v_min := r.score;
        end if;
        if v_max is null or r.score > v_max then
          v_max := r.score;
        end if;
      end if;
    end loop;

    if v_graded > 0 then
      v_avg := v_sum / v_graded;
    end if;

    -- case gives the label
    v_label := case
                 when v_graded = 0 then 'No results yet'
                 when v_avg >= 85 then 'Strong'
                 when v_avg >= 75 then 'Satisfactory'
                 else 'Needs Attention'
               end;

    -- keep track of the best course
    if v_graded > 0 and (v_best_avg is null or v_avg > v_best_avg) then
      v_best_avg := v_avg;
      v_best_course := v_course.course_code;
    end if;

    dbms_output.put_line('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    dbms_output.put_line('Instructor: ' || v_course.instructor);
    dbms_output.put_line('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
    dbms_output.put_line('Graded: ' || v_graded);
    dbms_output.put_line('Min: ' || nvl(to_char(v_min), 'n/a') || ' | Max: ' || nvl(to_char(v_max), 'n/a') ||
                         ' | Avg: ' || nvl(to_char(round(v_avg, 1)), 'n/a'));
    dbms_output.put_line('Label: ' || v_label);

    -- second pass: students below the course average
    dbms_output.put_line('Below average students:');
    for r in c_enr(v_course.course_id) loop
      if r.score is not null and r.score < v_avg then
        v_below := v_below + 1;
        dbms_output.put_line('  ' || r.full_name || ' (' || r.score || ')');
      end if;
    end loop;
    if v_below = 0 then
      dbms_output.put_line('  none');
    end if;

    v_total_below := v_total_below + v_below;
  end loop;
  close c_course;

  dbms_output.put_line('=== SUMMARY ===');
  dbms_output.put_line('Courses processed: ' || v_courses);
  dbms_output.put_line('Highest average: ' || nvl(v_best_course, 'n/a') || ' (' || round(v_best_avg, 1) || ')');
  dbms_output.put_line('Total below average students: ' || v_total_below);
exception
  when others then
    if c_course%isopen then
      close c_course;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/
