-- ===========================================
-- TASK B1: Implicit Cursor - SQL%ROWCOUNT and SQL%FOUND
-- name: Umutoniwase Justine | ID: 28782
-- ===========================================
begin
  update enrollments
  set status = 'Completed'
  where score is not null
    and course_id in (select course_id
                      from courses
                      where department = 'Mathematics');
  if sql%found then
    dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
  else
    dbms_output.put_line('No enrollments updated');
  end if;

  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/