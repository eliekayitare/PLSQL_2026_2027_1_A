-- ===========================================
-- script  :assignment3.sql 
-- course  : INSY 8311 - Database Development with PL/SQL
-- topic   : Assignment 3 - Cursors and Advanced Data Processing (group)


set serveroutput on size unlimited
set linesize 200
set pagesize 100

-- ===========================================
-- TASK A1: SQL - students with an average score of 85 or more
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
-- only graded enrollments are used (score is not null); the having clause keeps
-- the students with an average of 85 or more; rank() gives the position by average
select s.first_name || ' ' || s.last_name  as full_name,
       count(e.score)                      as graded_courses,
       round(avg(e.score), 1)              as average_score,
       max(e.score)                        as highest_score,
       rank() over (order by avg(e.score) desc) as score_rank
  from students s
  join enrollments e
    on e.student_id = s.student_id
 where e.score is not null
 group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
 order by score_rank;

-- ===========================================
-- TASK A2: numeric FOR loop with SELECT INTO (no cursors)
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  v_code      courses.course_code%type;
  v_credits   courses.credits%type;
  v_max       courses.max_students%type;
  v_enrolled  pls_integer;
  v_rate      number;                 -- fill rate in percent
  v_label     varchar2(20);
  v_low       pls_integer := 0;
  v_moderate  pls_integer := 0;
  v_high      pls_integer := 0;
begin
  for i in 101 .. 115 loop
    begin
      -- one select for the course and one select for its enrollments:
      -- two queries for every course
      select course_code, credits, max_students
        into v_code, v_credits, v_max
        from courses
       where course_id = i;

      select count(*)
        into v_enrolled
        from enrollments
       where course_id = i;

      v_rate := round(v_enrolled / nullif(v_max, 0) * 100, 1);

      v_label := case
                   when v_rate < 20 then 'Low Demand'
                   when v_rate < 50 then 'Moderate Demand'
                   else 'High Demand'
                 end;

      -- if statements keep one counter for each label
      if v_label = 'Low Demand' then
        v_low := v_low + 1;
      elsif v_label = 'Moderate Demand' then
        v_moderate := v_moderate + 1;
      else
        v_high := v_high + 1;
      end if;

      dbms_output.put_line(rpad(v_code, 8) || ' | credits ' || v_credits
                           || ' | enrolled ' || lpad(v_enrolled, 2)
                           || ' | fill ' || lpad(to_char(v_rate, 'FM990.0'), 5) || '% | ' || v_label);
    exception
      when no_data_found then
        dbms_output.put_line('course ' || i || ' not found');
    end;
  end loop;

  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Low Demand      : ' || v_low);
  dbms_output.put_line('Moderate Demand : ' || v_moderate);
  dbms_output.put_line('High Demand     : ' || v_high);
end;
/

-- ===========================================
-- TASK B1: SQL%FOUND and SQL%ROWCOUNT
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
begin
  -- one update; the mathematics courses are found with a subquery, not typed
  update enrollments
     set status = 'Completed'
   where score is not null
     and course_id in (select course_id
                         from courses
                        where department = 'Mathematics');

  -- the attributes of the implicit cursor must be read right after the update
  if sql%found then
    dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
  else
    dbms_output.put_line('No enrollments updated');
  end if;

  -- commit would have made the change permanent; rollback undoes it
  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/

-- ===========================================
-- TASK B2 (run 1): SQL%NOTFOUND - student 1050, course 999
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  v_student_id  enrollments.student_id%type := 1050;
  v_course_id   enrollments.course_id%type  := 999;
begin
  delete from enrollments
   where student_id = v_student_id
     and course_id  = v_course_id;

  if sql%notfound then
    dbms_output.put_line('No enrollment found for student ' || v_student_id
                         || ' in course ' || v_course_id);
  else
    dbms_output.put_line('Enrollment removed');
  end if;

  -- sql%isopen is always false: oracle opens the implicit cursor, runs the
  -- statement and closes the cursor itself before the next line runs,
  -- so the program can never find it open
  dbms_output.put_line('sql%isopen = '
                       || case when sql%isopen then 'TRUE' else 'FALSE' end);

  -- commit would have kept the delete; rollback undoes it
  rollback;
end;
/

-- ===========================================
-- TASK B2 (run 2): SQL%NOTFOUND - student 1050, course 105
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  v_student_id  enrollments.student_id%type := 1050;
  v_course_id   enrollments.course_id%type  := 105;
begin
  delete from enrollments
   where student_id = v_student_id
     and course_id  = v_course_id;

  if sql%notfound then
    dbms_output.put_line('No enrollment found for student ' || v_student_id
                         || ' in course ' || v_course_id);
  else
    dbms_output.put_line('Enrollment removed');
  end if;

  -- commit would have kept the delete; rollback undoes it
  rollback;
end;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  -- the students of the 2024-09-01 cohort, best gpa first (id breaks ties)
  cursor c_cohort is
    select student_id,
           first_name || ' ' || last_name as full_name,
           email,
           gpa
      from students
     where enrollment_date = date '2024-09-01'
     order by gpa desc, student_id;

  v_row      c_cohort%rowtype;          -- one record for a whole fetched row
  v_count    pls_integer := 0;
  v_gpa_sum  number := 0;
begin
  open c_cohort;
  loop
    fetch c_cohort into v_row;
    exit when c_cohort%notfound;

    v_count   := v_count + 1;
    v_gpa_sum := v_gpa_sum + v_row.gpa;   -- the average is built inside the loop

    dbms_output.put_line(v_count || '. ' || v_row.full_name || ' (' || v_row.student_id
                         || ') | ' || v_row.email || ' | GPA ' || to_char(v_row.gpa, 'FM0.0'));
  end loop;
  close c_cohort;

  dbms_output.put_line('Total students: ' || v_count);
  if v_count > 0 then
    dbms_output.put_line('Cohort average GPA: ' || to_char(v_gpa_sum / v_count, 'FM0.00'));
  end if;
exception
  when others then
    -- the cursor is closed here if an error happened while it was open
    if c_cohort%isopen then
      close c_cohort;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK C2: Cursor attributes
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  cursor c_top is
    select employee_id,
           first_name || ' ' || last_name as full_name,
           salary
      from employees
     order by salary desc;

  v_row  c_top%rowtype;
begin
  -- state before open
  dbms_output.put_line('Cursor state before open : '
                       || case when c_top%isopen then 'OPEN' else 'CLOSED' end);
  open c_top;
  dbms_output.put_line('Cursor state after open  : '
                       || case when c_top%isopen then 'OPEN' else 'CLOSED' end);

  loop
    fetch c_top into v_row;
    exit when c_top%notfound;
    -- %rowcount is the number of rows fetched so far: it numbers the lines ...
    dbms_output.put_line(c_top%rowcount || '. ' || v_row.full_name
                         || ' - RWF ' || to_char(v_row.salary, 'FM999,999,999'));
    -- ... and it stops the loop after five rows
    exit when c_top%rowcount >= 5;
  end loop;

  -- %rowcount is 5 here, not 40: it counts the rows fetched, and the loop
  -- stopped after five fetches although the table has more employees
  dbms_output.put_line('Rows fetched (%ROWCOUNT): ' || c_top%rowcount);
  close c_top;
  dbms_output.put_line('Cursor state after close : '
                       || case when c_top%isopen then 'OPEN' else 'CLOSED' end);
exception
  when others then
    if c_top%isopen then
      close c_top;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK D1: Course roster (cursor with a parameter and cursor FOR loop)
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  -- one parameter: the course; ungraded students come last
  cursor c_roster(p_course_id number) is
    select s.first_name || ' ' || s.last_name as full_name,
           e.score,
           e.grade
      from enrollments e
      join students s
        on s.student_id = e.student_id
     where e.course_id = p_course_id
     order by e.score desc nulls last, s.student_id;

  procedure print_roster(p_course_id in number) is
    v_name    courses.course_name%type;
    v_total   pls_integer := 0;
    v_graded  pls_integer := 0;
    v_sum     number := 0;
  begin
    select course_name into v_name from courses where course_id = p_course_id;
    dbms_output.put_line('=== ' || v_name || ' (course ' || p_course_id || ') ===');

    -- cursor for loop: open, fetch and close are done by the loop
    for r in c_roster(p_course_id) loop
      v_total := v_total + 1;
      if r.score is not null then
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
      end if;
      dbms_output.put_line(rpad(r.full_name, 20) || ' | '
                           || rpad(nvl(to_char(r.score, 'FM990.0'), 'Not graded'), 10)
                           || ' | ' || nvl(r.grade, '-'));
    end loop;

    if v_total = 0 then
      dbms_output.put_line('No students enrolled');
    else
      dbms_output.put_line('Students: ' || v_total || ' | Graded: ' || v_graded
                           || ' | Average of graded scores: '
                           || case when v_graded > 0
                                   then to_char(v_sum / v_graded, 'FM990.00')
                                   else 'n/a' end);
    end if;
  end print_roster;
begin
  print_roster(101);
  print_roster(103);
  print_roster(110);
end;
/

-- ===========================================
-- TASK D2: Staff above their department average
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  -- second cursor with two parameters
  cursor c_above(p_department varchar2, p_min_salary number) is
    select first_name || ' ' || last_name as full_name,
           salary
      from employees
     where department = p_department
       and salary > p_min_salary
     order by salary desc;

  v_avg     number;
  v_row     c_above%rowtype;
  v_in_dept pls_integer;
  v_total   pls_integer := 0;
begin
  -- outer cursor for loop over the departments
  for d in (select department_name from departments order by department_id) loop
    select avg(salary)
      into v_avg
      from employees
     where department = d.department_name;

    dbms_output.put_line('=== ' || d.department_name || ' ===');

    if v_avg is null then
      dbms_output.put_line('No staff in this department');
    else
      dbms_output.put_line('Average salary: RWF ' || to_char(v_avg, 'FM999,999,990.00'));
      v_in_dept := 0;

      -- the department average is the minimum salary of the inner cursor
      open c_above(d.department_name, v_avg);
      loop
        fetch c_above into v_row;
        exit when c_above%notfound;
        v_in_dept := v_in_dept + 1;
        v_total   := v_total + 1;
        dbms_output.put_line('  ' || rpad(v_row.full_name, 20)
                             || ' RWF ' || to_char(v_row.salary, 'FM999,999,999')
                             || ' | above average by RWF '
                             || to_char(v_row.salary - v_avg, 'FM999,999,990.00'));
      end loop;
      close c_above;

      if v_in_dept = 0 then
        dbms_output.put_line('  nobody earns more than the average');
      end if;
    end if;
  end loop;

  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Employees listed in total: ' || v_total);
exception
  when others then
    if c_above%isopen then
      close c_above;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK E1: One cursor variable, three reports (all four cases)
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
-- run_report is called once for each case, so the four outputs come from one block
declare
  procedure run_report(p_type in varchar2) is
    v_report  varchar2(20) := p_type;      -- HONOURS, PROBATION or NEW_INTAKE
    v_cur     sys_refcursor;               -- the cursor variable
    v_id      students.student_id%type;
    v_name    varchar2(100);
    v_gpa     students.gpa%type;
    v_date    students.enrollment_date%type;
  begin
    dbms_output.put_line('--- report: ' || v_report || ' ---');

    -- every query returns the same four columns
    if v_report = 'HONOURS' then
      open v_cur for
        select student_id, first_name || ' ' || last_name, gpa, enrollment_date
          from students
         where gpa >= 3.7
         order by gpa desc, student_id;
    elsif v_report = 'PROBATION' then
      open v_cur for
        select student_id, first_name || ' ' || last_name, gpa, enrollment_date
          from students
         where gpa < 3.0
         order by gpa, student_id;
    elsif v_report = 'NEW_INTAKE' then
      open v_cur for
        select student_id, first_name || ' ' || last_name, gpa, enrollment_date
          from students
         where enrollment_date >= date '2024-09-01'
         order by enrollment_date desc, student_id;
    else
      dbms_output.put_line('Unknown report type');   -- the cursor is not opened
      return;
    end if;

    -- one common loop for the three reports
    loop
      fetch v_cur into v_id, v_name, v_gpa, v_date;
      exit when v_cur%notfound;
      dbms_output.put_line(v_id || ' | ' || rpad(v_name, 18) || ' | GPA '
                           || to_char(v_gpa, 'FM0.0') || ' | ' || to_char(v_date, 'DD-MON-YYYY'));
    end loop;

    dbms_output.put_line('Rows: ' || v_cur%rowcount);
    close v_cur;
  exception
    when others then
      if v_cur%isopen then
        close v_cur;
      end if;
      raise;
  end run_report;
begin
  run_report('HONOURS');
  run_report('PROBATION');
  run_report('NEW_INTAKE');
  run_report('GRADUATES');    -- any other value
en
/

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF - score curve for course 101
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  -- for update locks the selected rows until the transaction ends, so nobody
  -- else can change them while the curve is applied (it protects against lost updates)
  cursor c_curve is
    select enrollment_id, student_id, score, grade
      from enrollments
     where course_id = 101
       and score is not null
       and score < 80
     order by student_id
       for update of score, grade;

  v_new_score  enrollments.score%type;
  v_new_grade  enrollments.grade%type;
  v_count      pls_integer := 0;
begin
  for r in c_curve loop
    -- 3 extra points, never above 100
    v_new_score := least(r.score + 3, 100);

    -- the letter grade is recalculated with the scale of assignment 2
    v_new_grade := case
                     when v_new_score >= 90 then 'A'
                     when v_new_score >= 80 then 'B'
                     when v_new_score >= 70 then 'C'
                     when v_new_score >= 60 then 'D'
                     else 'F'
                   end;

    -- changes only the row the cursor is on
    update enrollments
       set score = v_new_score,
           grade = v_new_grade
     where current of c_curve;

    v_count := v_count + 1;
    dbms_output.put_line('Student ' || r.student_id || ': '
                         || to_char(r.score, 'FM990.0') || ' (' || nvl(r.grade, '-') || ') -> '
                         || to_char(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  end loop;

  dbms_output.put_line('Enrollments curved: ' || v_count);

  -- the row locks are released when the transaction ends, with commit or rollback.
  -- commit would have saved the curve for good; rollback undoes it and frees the locks
  rollback;
end;
/

-- ===========================================
-- TASK G1: Computer Science course performance report
-- Student: Alliance Uwimbabazi | ID: 28756
-- ===========================================
declare
  -- outer explicit cursor: the computer science courses in course_code order
  cursor c_courses is
    select course_id, course_code, course_name, instructor, max_students
      from courses
     where department = 'Computer Science'
     order by course_code;

  -- inner cursor with a parameter: the enrollments of one course
  cursor c_enr(p_course_id number) is
    select s.first_name || ' ' || s.last_name as student_name,
           e.score
      from enrollments e
      join students s
        on s.student_id = e.student_id
     where e.course_id = p_course_id
     order by s.student_id;

  v_course     c_courses%rowtype;
  v_enrolled   pls_integer;
  v_graded     pls_integer;
  v_sum        number;
  v_min        number;
  v_max        number;
  v_avg        number;
  v_label      varchar2(20);
  v_below      pls_integer;
  v_processed  pls_integer := 0;
  v_below_all  pls_integer := 0;
  v_best_avg   number;
  v_best_code  courses.course_code%type;
begin
  open c_courses;
  loop
    fetch c_courses into v_course;
    exit when c_courses%notfound;

    v_processed := v_processed + 1;
    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_min := null;    v_max := null;  v_avg := null;

    -- first pass over the enrollments: count, sum, minimum and maximum
    for r in c_enr(v_course.course_id) loop
      v_enrolled := v_enrolled + 1;
      if r.score is not null then
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        if v_min is null or r.score < v_min then v_min := r.score; end if;
        if v_max is null or r.score > v_max then v_max := r.score; end if;
      end if;
    end loop;

    if v_graded > 0 then
      v_avg := v_sum / v_graded;
    end if;

    v_label := case
                 when v_avg is null then 'No results yet'
                 when v_avg >= 85   then 'Strong'
                 when v_avg >= 75   then 'Satisfactory'
                 else 'Needs Attention'
               end;

    -- the course with the best average is tracked for the summary
    if v_avg is not null and (v_best_avg is null or v_avg > v_best_avg) then
      v_best_avg  := v_avg;
      v_best_code := v_course.course_code;
    end if;

    dbms_output.put_line('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    dbms_output.put_line('Instructor : ' || v_course.instructor);
    dbms_output.put_line('Enrolled   : ' || v_enrolled || ' of ' || v_course.max_students);
    dbms_output.put_line('Graded     : ' || v_graded);
    if v_graded > 0 then
      dbms_output.put_line('Min / Max / Average: ' || to_char(v_min, 'FM990.0') || ' / '
                           || to_char(v_max, 'FM990.0') || ' / ' || to_char(v_avg, 'FM990.00'));
    end if;
    dbms_output.put_line('Label      : ' || v_label);

    -- second pass: the students who scored below the average of the course
    v_below := 0;
    if v_avg is not null then
      dbms_output.put_line('Below average:');
      for r in c_enr(v_course.course_id) loop
        if r.score is not null and r.score < v_avg then
          v_below := v_below + 1;
          dbms_output.put_line('  ' || r.student_name || ' (' || to_char(r.score, 'FM990.0') || ')');
        end if;
      end loop;
      if v_below = 0 then
        dbms_output.put_line('  (nobody)');
      end if;
    end if;
    v_below_all := v_below_all + v_below;
  end loop;
  close c_courses;

  dbms_output.put_line('========================================');
  dbms_output.put_line('Courses processed          : ' || v_processed);
  dbms_output.put_line('Highest average score      : '
                       || nvl(v_best_code, 'n/a')
                       || case when v_best_avg is not null
                               then ' (' || to_char(v_best_avg, 'FM990.00') || ')' end);
  dbms_output.put_line('Below-average students found: ' || v_below_all);
exception
  when others then
    if c_courses%isopen then
      close c_courses;
    end if;
    raise;
end;
/