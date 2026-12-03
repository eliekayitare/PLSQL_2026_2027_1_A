-- ===========================================
-- TASK D1: Cursor with a Parameter and Cursor FOR Loop - Course Roster
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================

declare
  cursor c_courses is
    select course_id, course_name
    from courses
    where course_id in (101, 103, 110)
    order by course_id;

  cursor c_roster (p_course_id courses.course_id%type) is
    select s.first_name || ' ' || s.last_name as full_name,
           e.score,
           e.grade
    from enrollments e
    join students s on s.student_id = e.student_id
    where e.course_id = p_course_id
    order by e.score desc nulls last, s.last_name;

  v_total  number;
  v_graded number;
  v_sum    number;
begin
  for r_course in c_courses loop
   
    v_total  := 0;
    v_graded := 0;
    v_sum    := 0;

    dbms_output.put_line('==== ' || r_course.course_id || ' - ' || r_course.course_name || ' ====');

    for r_student in c_roster(r_course.course_id) loop
      v_total := v_total + 1;

      if r_student.score is null then
        dbms_output.put_line('  ' || r_student.full_name || ' | Not graded');
      else
        v_graded := v_graded + 1;
        v_sum    := v_sum + r_student.score;
        dbms_output.put_line('  ' || r_student.full_name || ' | ' || r_student.score
                             || ' (' || r_student.grade || ')');
      end if;
    end loop;

    if v_total = 0 then
      dbms_output.put_line('  No students enrolled');
    else
      dbms_output.put_line('  Students: ' || v_total || ' | Graded: ' || v_graded);
      if v_graded > 0 then
        dbms_output.put_line('  Average of graded scores: ' || to_char(round(v_sum / v_graded, 2), 'fm990.00'));
      else
        dbms_output.put_line('  Average of graded scores: no graded scores yet');
      end if;
    end if;

    dbms_output.put_line('');
  end loop;
end;
/

