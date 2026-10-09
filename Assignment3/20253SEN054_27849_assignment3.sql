-- Section E

-- ===========================================
-- TASK E1: One cursor variable, three reports
-- Student 1: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Student 2: Merveille Kabisuba Sekya | ID: 27849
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
-- Student 1: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Student 2: Merveille Kabisuba Sekya | ID: 27849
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
-- Student 1: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- Student 2: Merveille Kabisuba Sekya | ID: 27849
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