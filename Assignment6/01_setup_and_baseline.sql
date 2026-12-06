set serveroutput on size unlimited

-- Phase 0.1: ENROLLMENT_AUDIT and its sequence.
-- The old_/new_ columns copy their data types from ENROLLMENTS (read from
-- USER_TAB_COLUMNS), so they always match the real table.
declare
  v_count pls_integer;

  function type_of (p_column in varchar2) return varchar2 is
    v_type varchar2(60);
  begin
    select data_type
           || case
                when data_type in ('VARCHAR2', 'CHAR')
                  then '(' || char_length
                       || case char_used when 'C' then ' char)' else ' byte)' end
                when data_type = 'NUMBER' and data_precision is not null
                  then '(' || data_precision || ',' || nvl(data_scale, 0) || ')'
              end
      into v_type
      from user_tab_columns
     where table_name  = 'ENROLLMENTS'
       and column_name = p_column;

    return v_type;
  end type_of;
begin
  select count(*)
    into v_count
    from user_tables
   where table_name = 'ENROLLMENT_AUDIT';

  if v_count = 0 then
    execute immediate
         'create table enrollment_audit ('
      || '  audit_id      number constraint pk_enrollment_audit primary key,'
      || '  enrollment_id ' || type_of('ENROLLMENT_ID') || ','
      || '  student_id    ' || type_of('STUDENT_ID')    || ','
      || '  course_id     ' || type_of('COURSE_ID')     || ','
      || '  action        char(1) not null'
      || '                constraint chk_enrollment_audit_action'
      || '                check (action in (''I'', ''U'', ''D'')),'
      || '  old_status    ' || type_of('STATUS') || ','
      || '  new_status    ' || type_of('STATUS') || ','
      || '  old_score     ' || type_of('SCORE')  || ','
      || '  new_score     ' || type_of('SCORE')  || ','
      || '  old_grade     ' || type_of('GRADE')  || ','
      || '  new_grade     ' || type_of('GRADE')  || ','
      || '  changed_by    varchar2(30) default user,'
      || '  changed_at    timestamp    default systimestamp'
      || ')';
    dbms_output.put_line('ENROLLMENT_AUDIT created.');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT already exists, kept as is.');
  end if;

  select count(*)
    into v_count
    from user_sequences
   where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

  if v_count = 0 then
    execute immediate 'create sequence enrollment_audit_seq start with 1 increment by 1';
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ created.');
  else
    dbms_output.put_line('ENROLLMENT_AUDIT_SEQ already exists, kept as is.');
  end if;
end;
/

-- the audit table, then the ENROLLMENTS columns it copies its types from
select table_name, column_name, data_type, data_length, data_precision,
       data_scale, nullable, data_default
  from user_tab_columns
 where table_name = 'ENROLLMENT_AUDIT'
    or (table_name = 'ENROLLMENTS'
        and column_name in ('ENROLLMENT_ID', 'STUDENT_ID', 'COURSE_ID',
                            'STATUS', 'SCORE', 'GRADE'))
 order by table_name desc, column_id;

-- Phase 0.2, query 1: grade mismatches
-- graded enrollments whose stored grade is not the grade R5 gives for the score
select *
  from (select e.enrollment_id,
               s.first_name || ' ' || s.last_name as student_name,
               c.course_code,
               e.score,
               e.grade                            as stored_grade,
               case
                 when e.score >= 90 then 'A'
                 when e.score >= 80 then 'B'
                 when e.score >= 70 then 'C'
                 when e.score >= 60 then 'D'
                 else 'F'
               end                                as correct_grade
          from enrollments e
          join students    s on s.student_id = e.student_id
          join courses     c on c.course_id  = e.course_id
         where e.score is not null)
 where stored_grade is null
    or stored_grade <> correct_grade
 order by enrollment_id;

-- Phase 0.2, query 2: capacity check
-- courses whose Active enrollments are more than max_students (empty is a valid answer)
select c.course_id,
       c.course_code,
       c.max_students,
       count(e.enrollment_id) as active_enrollments
  from courses     c
  join enrollments e
    on e.course_id = c.course_id
   and e.status    = 'Active'
 group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students
 order by c.course_code;

-- Phase 0.2, query 3: formatting check
-- students whose email is not lower case or whose names are not proper case
select student_id,
       first_name,
       last_name,
       email,
       case when email      <> lower(email)        then 'email '      end
       || case when first_name <> initcap(first_name) then 'first_name ' end
       || case when last_name  <> initcap(last_name)  then 'last_name'   end as problem
  from students
 where email      <> lower(email)
    or first_name <> initcap(first_name)
    or last_name  <> initcap(last_name)
 order by student_id;
