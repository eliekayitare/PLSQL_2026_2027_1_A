-- ===========================================
-- script  : 01_setup_and_baseline.sql
-- phase   : 0 - audit table and sql baseline
-- author  : Alliance | id: 28756
-- ===========================================
-- assumed columns (check with desc and adjust if yours differ):
--   students(student_id, first_name, last_name, email, status, gpa)
--   courses(course_id, course_code, max_students, ...)
--   enrollments(enrollment_id, student_id, course_id, enrollment_date, status, score, grade)

set serveroutput on size unlimited
set linesize 200
set pagesize 100

-- 0.1 the audit table and its sequence
-- the audit columns get exactly the same data types as the columns of
-- enrollments: the types are read from user_tab_columns, not guessed
declare
  v_count number;

  function col_type(p_col in varchar2) return varchar2 is
    v_type  user_tab_columns.data_type%type;
    v_len   user_tab_columns.char_length%type;
    v_prec  user_tab_columns.data_precision%type;
    v_scale user_tab_columns.data_scale%type;
  begin
    select data_type, char_length, data_precision, data_scale
      into v_type, v_len, v_prec, v_scale
      from user_tab_columns
     where table_name  = 'ENROLLMENTS'
       and column_name = upper(p_col);

    return case
             when v_type in ('VARCHAR2', 'CHAR') then v_type || '(' || v_len || ')'
             when v_type = 'NUMBER' and v_prec is null then 'number'
             when v_type = 'NUMBER' then 'number(' || v_prec || ',' || nvl(v_scale, 0) || ')'
             else v_type
           end;
  end col_type;
begin
  select count(*) into v_count
    from user_sequences
   where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

  if v_count = 0 then
    execute immediate
      'create sequence enrollment_audit_seq start with 1 increment by 1 nocache';
    dbms_output.put_line('sequence enrollment_audit_seq created');
  else
    dbms_output.put_line('sequence enrollment_audit_seq already exists - kept');
  end if;

  select count(*) into v_count
    from user_tables
   where table_name = 'ENROLLMENT_AUDIT';

  if v_count = 0 then
    execute immediate
      'create table enrollment_audit ('
      || 'audit_id      number primary key, '
      || 'enrollment_id ' || col_type('enrollment_id') || ', '
      || 'student_id    ' || col_type('student_id')    || ', '
      || 'course_id     ' || col_type('course_id')     || ', '
      || 'action        char(1) not null, '
      || 'old_status    ' || col_type('status') || ', '
      || 'new_status    ' || col_type('status') || ', '
      || 'old_score     ' || col_type('score')  || ', '
      || 'new_score     ' || col_type('score')  || ', '
      || 'old_grade     ' || col_type('grade')  || ', '
      || 'new_grade     ' || col_type('grade')  || ', '
      || 'changed_by    varchar2(30) default user, '
      || 'changed_at    timestamp default systimestamp, '
      || 'constraint ck_enrollment_audit_action check (action in (''I'', ''U'', ''D''))'
      || ')';
    dbms_output.put_line('table enrollment_audit created');
  else
    dbms_output.put_line('table enrollment_audit already exists - kept');
  end if;
end;
/

-- the columns of the new table (screenshot this)
select column_name, data_type, data_length, data_precision, data_scale
  from user_tab_columns
 where table_name = 'ENROLLMENT_AUDIT'
 order by column_id;

-- 0.2 query 1: grade mismatches (correct grade calculated with case, rule r5)
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code,
       e.score,
       e.grade as stored_grade,
       case
         when e.score >= 90 then 'A'
         when e.score >= 80 then 'B'
         when e.score >= 70 then 'C'
         when e.score >= 60 then 'D'
         else 'F'
       end as correct_grade
  from enrollments e
  join students s on s.student_id = e.student_id
  join courses  c on c.course_id  = e.course_id
 where e.score is not null
   and nvl(e.grade, '#') <> case
                              when e.score >= 90 then 'A'
                              when e.score >= 80 then 'B'
                              when e.score >= 70 then 'C'
                              when e.score >= 60 then 'D'
                              else 'F'
                            end
 order by e.enrollment_id;

-- 0.2 query 2: capacity check (courses with more active enrollments than seats)
select c.course_code,
       c.max_students,
       count(*) as active_enrollments
  from courses c
  join enrollments e on e.course_id = c.course_id
 where e.status = 'Active'
 group by c.course_code, c.max_students
having count(*) > c.max_students
 order by c.course_code;

-- 0.2 query 3: formatting check (email not lower case, names not proper case)
select student_id, first_name, last_name, email
  from students
 where email      <> lower(email)
    or first_name <> initcap(first_name)
    or last_name  <> initcap(last_name)
 order by student_id;