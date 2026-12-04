-- 0.1 Audit table and sequence (R7)
declare
    v_seq_cnt number;
    v_tbl_cnt number;
begin
    select count(*)
    into v_seq_cnt
    from user_sequences
    where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    if v_seq_cnt = 0 then
        execute immediate '
            create sequence enrollment_audit_seq
            start with 1
            increment by 1';
    end if;

    select count(*)
    into v_tbl_cnt
    from user_tables
    where table_name = 'ENROLLMENT_AUDIT';

    if v_tbl_cnt = 0 then
        execute immediate '
            create table enrollment_audit (
                audit_id      number primary key,
                enrollment_id number,
                student_id    number,
                course_id     number,
                action        char(1) not null check (action in (''I'', ''U'', ''D'')),
                old_status    varchar2(20),
                new_status    varchar2(20),
                old_score     number(5,2),
                new_score     number(5,2),
                old_grade     varchar2(2),
                new_grade     varchar2(2),
                changed_by    varchar2(30) default user,
                changed_at    timestamp default systimestamp
            )';
    end if;
end;
/

-- 0.2.1 Grade mismatches (compare stored grade against score-derived grade)
select
    e.enrollment_id,
    s.first_name || ' ' || s.last_name as student_name,
    c.course_code,
    e.score,
    e.grade as stored_grade,
    case
        when e.score is null then null
        when round(e.score / 0.5) * 0.5 >= 90 then 'A'
        when round(e.score / 0.5) * 0.5 >= 80 then 'B'
        when round(e.score / 0.5) * 0.5 >= 70 then 'C'
        when round(e.score / 0.5) * 0.5 >= 60 then 'D'
        else 'F'
    end as expected_grade
from enrollments e
join students s on e.student_id = s.student_id
join courses c on e.course_id = c.course_id
where e.score is not null
  and nvl(e.grade, 'X') != nvl(
      case
          when round(e.score / 0.5) * 0.5 >= 90 then 'A'
          when round(e.score / 0.5) * 0.5 >= 80 then 'B'
          when round(e.score / 0.5) * 0.5 >= 70 then 'C'
          when round(e.score / 0.5) * 0.5 >= 60 then 'D'
          else 'F'
      end,
      'X'
  )
order by e.enrollment_id;

-- 0.2.2 Capacity check (Active enrollments > max_students)
select
    c.course_id,
    c.course_code,
    c.max_students,
    count(e.enrollment_id) as active_enrollments
from courses c
join enrollments e on c.course_id = e.course_id
where e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students
order by c.course_id;

-- 0.2.3 Formatting check (email not lowercase, or first/last name not initcap)
select
    student_id,
    first_name,
    last_name,
    email,
    status
from students
where email != lower(email)
   or first_name != initcap(first_name)
   or last_name != initcap(last_name)
order by student_id;