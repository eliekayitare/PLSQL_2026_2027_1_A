-- ===========================================
-- TASK A2: PL/SQL Fundamentals - Course Fill Rate (no cursors)
-- name: Umutoniwase Justine | ID: 28782
-- ===========================================
declare
  
  v_course_code    courses.course_code%type;
  v_credits        courses.credits%type;
  v_max_students   courses.max_students%type;

  v_enrolled       number;
  v_fill_rate      number;
  v_label          varchar2(20);
  v_low_count      number := 0;
  v_moderate_count number := 0;
  v_high_count     number := 0;
begin
  dbms_output.put_line('COURSE FILL RATE REPORT');
  dbms_output.put_line('----------------------------------------------------------------');

  for v_course_id in 101 .. 115 loop
   
    select course_code, credits, max_students
    into v_course_code, v_credits, v_max_students
    from courses
    where course_id = v_course_id;

    select count(*)
    into v_enrolled
    from enrollments
    where course_id = v_course_id;
    v_fill_rate := v_enrolled / v_max_students * 100;

    v_label := case
                 when v_fill_rate < 20 then 'Low Demand'
                 when v_fill_rate < 50 then 'Moderate Demand'
                 else 'High Demand'
               end;
    if v_label = 'Low Demand' then
      v_low_count := v_low_count + 1;
    elsif v_label = 'Moderate Demand' then
      v_moderate_count := v_moderate_count + 1;
    else
      v_high_count := v_high_count + 1;
    end if;

    dbms_output.put_line(v_course_code || ' | Credits: ' || v_credits
                         || ' | Enrolled: ' || v_enrolled || '/' || v_max_students
                         || ' | Fill rate: ' || to_char(round(v_fill_rate, 1), 'fm990.0') || '%'
                         || ' | ' || v_label);
  end loop;

  dbms_output.put_line('----------------------------------------------------------------');
  dbms_output.put_line('Low Demand courses     : ' || v_low_count);
  dbms_output.put_line('Moderate Demand courses: ' || v_moderate_count);
  dbms_output.put_line('High Demand courses    : ' || v_high_count);
end;
/
