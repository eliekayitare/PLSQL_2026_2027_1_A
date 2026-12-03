-- ===========================================
-- TASK B2: Implicit Cursor - SQL%NOTFOUND (Run 2: student 1050, course 105)
-- name: Umutoniwase Justine | ID: 28782
-- ===========================================

declare
  v_student_id enrollments.student_id%type := 1050;
  v_course_id  enrollments.course_id%type  := 105;
begin
  delete from enrollments
  where student_id = v_student_id
    and course_id = v_course_id;

  if sql%notfound then
    dbms_output.put_line('No enrollment found for student ' || v_student_id
                         || ' in course ' || v_course_id);
  else
    dbms_output.put_line('Enrollment removed');
  end if;
  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/