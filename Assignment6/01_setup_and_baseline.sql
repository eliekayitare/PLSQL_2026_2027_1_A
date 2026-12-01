-- ===========================================
-- script  : setup_and_baseline
-- purpose : create enrollment audit table and sequence; capture baseline
-- rules   : assignment 5 baseline
-- public  : audit setup and baseline queries
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

set serveroutput on;

declare
    n number;
    ddl varchar2(4000);

    function col_type(p_col varchar2)
    return varchar2 is
        t varchar2(200);
        dt varchar2(128);
        len number;
        prec number;
        sc number;
        ch varchar2(1);
    begin
        select data_type, data_length, data_precision,
               data_scale, char_used
        into dt, len, prec, sc, ch
        from user_tab_columns
        where table_name = 'ENROLLMENTS'
        and column_name = upper(p_col);

        if dt = 'NUMBER' then
            if prec is null then
                t := 'number';
            elsif sc is null then
                t := 'number(' || prec || ')';
            else
                t := 'number(' || prec || ',' || sc || ')';
            end if;

        elsif dt in ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR') then
            t := dt || '(' || len ||
                 case
                     when ch = 'C' and dt in ('VARCHAR2', 'CHAR')
                     then ' char'
                 end || ')';

        else
            t := dt;
        end if;

        return t;
    end col_type;

begin
    select count(*)
    into n
    from user_tables
    where table_name = 'ENROLLMENT_AUDIT';

    if n = 0 then

        ddl := 'create table enrollment_audit (
                    audit_id number primary key,
                    enrollment_id number,
                    student_id number,
                    course_id number,
                    action char(1) not null,
                    old_status ' || col_type('STATUS') || ',
                    new_status ' || col_type('STATUS') || ',
                    old_score ' || col_type('SCORE') || ',
                    new_score ' || col_type('SCORE') || ',
                    old_grade ' || col_type('GRADE') || ',
                    new_grade ' || col_type('GRADE') || ',
                    changed_by varchar2(30) default user,
                    changed_at timestamp default systimestamp,
                    constraint ck_enrollment_audit_action
                    check (action in (''I'', ''U'', ''D''))
                )';

        execute immediate ddl;

        dbms_output.put_line('enrollment_audit table created.');

    else
        dbms_output.put_line('enrollment_audit table already exists.');
    end if;

    select count(*)
    into n
    from user_sequences
    where sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    if n = 0 then
        execute immediate
            'create sequence enrollment_audit_seq start with 1 increment by 1';

        dbms_output.put_line('enrollment_audit_seq created.');

    else
        dbms_output.put_line('enrollment_audit_seq already exists.');
    end if;

end;
/

-- ===========================================
-- baseline: incorrect stored grades
-- ===========================================

select e.enrollment_id,
       s.first_name || ' ' || s.last_name student_name,
       c.course_code,
       e.score,
       e.grade stored_grade,
       case
           when e.score >= 90 then 'A'
           when e.score >= 80 then 'B'
           when e.score >= 70 then 'C'
           when e.score >= 60 then 'D'
           else 'F'
       end correct_grade
from enrollments e
join students s
    on s.student_id = e.student_id
join courses c
    on c.course_id = e.course_id
where e.score is not null
and nvl(e.grade, '#') <>
    case
        when e.score >= 90 then 'A'
        when e.score >= 80 then 'B'
        when e.score >= 70 then 'C'
        when e.score >= 60 then 'D'
        else 'F'
    end;

-- ===========================================
-- baseline: courses exceeding capacity
-- ===========================================

select c.course_id,
       c.course_code,
       c.max_students,
       count(case
                 when e.status = 'Active' then 1
             end) active_count
from courses c
left join enrollments e
    on e.course_id = c.course_id
group by c.course_id,
         c.course_code,
         c.max_students
having count(case
                 when e.status = 'Active' then 1
             end) > c.max_students;

-- ===========================================
-- baseline: student formatting violations
-- ===========================================

select student_id,
       first_name,
       last_name,
       email
from students
where email <> lower(email)
or first_name <> initcap(first_name)
or last_name <> initcap(last_name);