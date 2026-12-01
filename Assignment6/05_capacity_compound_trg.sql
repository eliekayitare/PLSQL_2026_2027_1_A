-- ============================================================================
-- SCRIPT  : 05_capacity_compound_trg.sql
-- Purpose : Phase 4 - Compound trigger enforcing course capacity (Rule R4)
--           without ORA-04091 mutating-table errors on multi-row DML
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- ============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : COMPOUND (AFTER EACH ROW + AFTER STATEMENT)
-- Events : INSERT OR UPDATE OF course_id, status
-- Rules  : R4
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_enrollments_capacity
for insert or update of course_id, status on enrollments
compound trigger

    type t_course_map is table of boolean index by pls_integer;
    g_affected_courses t_course_map;

    after each row is
    begin
        if :new.course_id is not null then
            g_affected_courses(:new.course_id) := true;
        end if;
        if updating and :old.course_id is not null then
            g_affected_courses(:old.course_id) := true;
        end if;
    end after each row;

    after statement is
        v_course_id    pls_integer;
        v_course_code  courses.course_code%type;
        v_max_students courses.max_students%type;
        v_active_count pls_integer;
    begin
        v_course_id := g_affected_courses.first;
        while v_course_id is not null loop
            select course_code, max_students
              into v_course_code, v_max_students
              from courses
             where course_id = v_course_id;

            select count(*)
              into v_active_count
              from enrollments
             where course_id = v_course_id
               and status = 'Active';

            if v_active_count > v_max_students then
                g_affected_courses.delete;
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_course_full,
                    v_course_code || ' has ' || v_active_count
                    || ' active enrollments (max ' || v_max_students || ')'
                );
            end if;

            v_course_id := g_affected_courses.next(v_course_id);
        end loop;

        g_affected_courses.delete;
    exception
        when others then
            g_affected_courses.delete;
            raise;
    end after statement;

end trg_enrollments_capacity;
/

-- ----------------------------------------------------------------------------
-- Verify compound trigger status
-- ----------------------------------------------------------------------------
select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_CAPACITY';

-- ----------------------------------------------------------------------------
-- Quick mutating-table verification (multi-row INSERT test, rolled back)
-- ----------------------------------------------------------------------------
declare
    v_course_id    courses.course_id%type;
    v_course_code  courses.course_code%type;
    v_max_students courses.max_students%type;
    v_active_cnt   pls_integer;
    v_seats_left   pls_integer;
    v_inserted     pls_integer := 0;
begin
    savepoint sp_cap_check;

    -- Pick a course with at least 2 open seats
    select c.course_id, c.course_code, c.max_students,
           (select count(*) from enrollments e
             where e.course_id = c.course_id and e.status = 'Active')
      into v_course_id, v_course_code, v_max_students, v_active_cnt
      from courses c
     where c.max_students - (select count(*) from enrollments e
                              where e.course_id = c.course_id and e.status = 'Active') >= 2
       and not regexp_like(upper(trim(c.course_code)), '^[A-Z]+5[0-9]{2}$')
       and rownum = 1;

    v_seats_left := v_max_students - v_active_cnt;
    dbms_output.put_line('Testing multi-row insert on ' || v_course_code
        || ' (active=' || v_active_cnt || ', max=' || v_max_students || ')');

    -- Multi-row INSERT filling remaining capacity in a single SQL statement
    insert into enrollments (enrollment_id, student_id, course_id, status)
    select enrollment_seq.nextval, s.student_id, v_course_id, 'Active'
      from students s
     where s.status = 'Active'
       and not exists (
           select 1 from enrollments e
            where e.student_id = s.student_id
              and e.course_id  = v_course_id
       )
       and rownum <= v_seats_left;

    v_inserted := sql%rowcount;
    dbms_output.put_line('Multi-row INSERT succeeded without ORA-04091 ('
        || v_inserted || ' rows inserted up to capacity).');

    -- Next insert must fail cleanly with -20103 (Course is full)
    begin
        insert into enrollments (enrollment_id, student_id, course_id, status)
        select enrollment_seq.nextval, s.student_id, v_course_id, 'Active'
          from students s
         where s.status = 'Active'
           and not exists (
               select 1 from enrollments e
                where e.student_id = s.student_id
                  and e.course_id  = v_course_id
           )
           and rownum = 1;
    exception
        when others then
            dbms_output.put_line('Overflow INSERT blocked cleanly | SQLCODE = '
                || sqlcode || ' | ' || sqlerrm);
    end;

    rollback to sp_cap_check;
end;
/
