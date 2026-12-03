-- ===========================================
-- TASK G1: Combined Challenge - Computer Science Course Performance Report
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================
-- outer cursor: explicit open-fetch-close over computer science courses (course_code order)
-- inner cursor: parameter p_course_id, processed with cursor for loops
-- the inner cursor is looped twice per course:
--   pass 1 calculates count, min, max and average
--   pass 2 lists the students below the average (the average is only known after pass 1)
-- every figure is calculated inside the loops, with no aggregate query
declare
  cursor c_cs_courses is
    select course_id, course_code, course_name, instructor, max_students
    from courses
    where department = 'Computer Science'
    order by course_code;

  cursor c_course_enrollments (p_course_id courses.course_id%type) is
    select s.first_name || ' ' || s.last_name as full_name,
           e.score
    from enrollments e
    join students s on s.student_id = e.student_id
    where e.course_id = p_course_id
    order by e.score desc nulls last, s.last_name;

  r_course      c_cs_courses%rowtype;

  -- per-course figures
  v_enrolled    number;
  v_graded      number;
  v_sum         number;
  v_min_score   enrollments.score%type;
  v_max_score   enrollments.score%type;
  v_avg_score   number;
  v_label       varchar2(20);
  v_below_count number;

  -- summary figures
  v_courses_processed number := 0;
  v_best_course_code  courses.course_code%type;
  v_best_course_name  courses.course_name%type;
  v_best_avg          number;
  v_total_below       number := 0;
begin
  dbms_output.put_line('COMPUTER SCIENCE COURSE PERFORMANCE REPORT');
  dbms_output.put_line('================================================================');

  open c_cs_courses;
  loop
    fetch c_cs_courses into r_course;
    exit when c_cs_courses%notfound;

    v_courses_processed := v_courses_processed + 1;

    -- reset the per-course figures
    v_enrolled    := 0;
    v_graded      := 0;
    v_sum         := 0;
    v_min_score   := null;
    v_max_score   := null;
    v_avg_score   := null;
    v_below_count := 0;

    -- pass 1: count students and calculate min, max and total of graded scores
    for r_enr in c_course_enrollments(r_course.course_id) loop
      v_enrolled := v_enrolled + 1;

      if r_enr.score is not null then
        v_graded := v_graded + 1;
        v_sum    := v_sum + r_enr.score;

        if v_min_score is null or r_enr.score < v_min_score then
          v_min_score := r_enr.score;
        end if;

        if v_max_score is null or r_enr.score > v_max_score then
          v_max_score := r_enr.score;
        end if;
      end if;
    end loop;

    if v_graded > 0 then
      v_avg_score := v_sum / v_graded;
    end if;

    -- performance label
    v_label := case
                 when v_graded = 0 then 'No results yet'
                 when v_avg_score >= 85 then 'Strong'
                 when v_avg_score >= 75 then 'Satisfactory'
                 else 'Needs Attention'
               end;

    dbms_output.put_line(r_course.course_code || ' - ' || r_course.course_name);
    dbms_output.put_line('  Instructor : ' || r_course.instructor);
    dbms_output.put_line('  Enrolled   : ' || v_enrolled || ' / ' || r_course.max_students);
    dbms_output.put_line('  Graded     : ' || v_graded);

    if v_graded > 0 then
      dbms_output.put_line('  Min / Max  : ' || v_min_score || ' / ' || v_max_score);
      dbms_output.put_line('  Average    : ' || to_char(round(v_avg_score, 2), 'fm990.00'));
    else
      dbms_output.put_line('  Min / Max  : -');
      dbms_output.put_line('  Average    : -');
    end if;

    dbms_output.put_line('  Performance: ' || v_label);

    -- pass 2: list the students scoring below the course average
    if v_graded > 0 then
      dbms_output.put_line('  Below the course average:');
      for r_enr in c_course_enrollments(r_course.course_id) loop
        if r_enr.score < v_avg_score then
          v_below_count := v_below_count + 1;
          dbms_output.put_line('    - ' || r_enr.full_name || ' (' || r_enr.score || ')');
        end if;
      end loop;

      if v_below_count = 0 then
        dbms_output.put_line('    None');
      end if;

      -- keep the course with the highest average
      if v_best_avg is null or v_avg_score > v_best_avg then
        v_best_avg         := v_avg_score;
        v_best_course_code := r_course.course_code;
        v_best_course_name := r_course.course_name;
      end if;
    end if;

    v_total_below := v_total_below + v_below_count;
    dbms_output.put_line('----------------------------------------------------------------');
  end loop;
  close c_cs_courses;

  dbms_output.put_line('SUMMARY');
  dbms_output.put_line('  Courses processed          : ' || v_courses_processed);
  if v_best_avg is not null then
    dbms_output.put_line('  Highest average score      : ' || v_best_course_code || ' - '
                         || v_best_course_name || ' (' || to_char(round(v_best_avg, 2), 'fm990.00') || ')');
  else
    dbms_output.put_line('  Highest average score      : no graded course');
  end if;
  dbms_output.put_line('  Below-average students found: ' || v_total_below);
exception
  when others then
    if c_cs_courses%isopen then
      close c_cs_courses;
    end if;
    dbms_output.put_line('Error: ' || sqlerrm);
end;
/
