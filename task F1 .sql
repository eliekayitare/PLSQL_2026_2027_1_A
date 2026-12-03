-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF - Score Curve for Course 101
-- Student: Umutoniwase Justine | ID: 28782
-- ===========================================
declare
  cursor c_curve is
    select student_id, score, grade
    from enrollments
    where course_id = 101
      and score is not null
      and score < 80
    order by score
    for update of score, grade;

  v_new_score enrollments.score%type;
  v_new_grade enrollments.grade%type;
  v_count     number := 0;
begin
  for r_enr in c_curve loop
    -- add 3 points but never go above 100
    v_new_score := least(r_enr.score + 3, 100);

    -- recalculate the letter grade with the assignment 2 scale
    v_new_grade := case
                     when v_new_score >= 90 then 'A'
                     when v_new_score >= 80 then 'B'
                     when v_new_score >= 70 then 'C'
                     when v_new_score >= 60 then 'D'
                     else 'F'
                   end;

    update enrollments
    set score = v_new_score,
        grade = v_new_grade
    where current of c_curve;

    v_count := v_count + 1;

    -- old grade is printed as stored in the table, new grade is the recalculated one
    dbms_output.put_line('Student ' || r_enr.student_id || ': '
                         || to_char(r_enr.score, 'fm990.0') || ' (' || r_enr.grade || ') -> '
                         || to_char(v_new_score, 'fm990.0') || ' (' || v_new_grade || ')');
  end loop;

  dbms_output.put_line('Enrollments curved: ' || v_count);

 
  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/

