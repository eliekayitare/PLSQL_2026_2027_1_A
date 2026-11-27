-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : cleans names and e-mail, defaults and checks the status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace trigger trg_students_validate
before insert or update on STUDENTS
for each row
begin
    :new.first_name := initcap(trim(:new.first_name));
    :new.last_name := initcap(trim(:new.last_name));
    :new.email := lower(trim(:new.email));

    if :new.status is null then
        :new.status := reg_constants_pkg.c_student_active;
    end if;

    if :new.email is not null
       and (instr(:new.email, '@') = 0
            or instr(:new.email, '.', instr(:new.email, '@') + 1) = 0) then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'e-mail ' || :new.email || ' must contain @ and a dot after it');
    end if;

    if :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'status ' || :new.status || ' is not allowed');
    end if;
end;
/


create or replace trigger trg_enrollments_before_insert
before insert on ENROLLMENTS
for each row
declare
    v_status      STUDENTS.status%type;
    v_gpa         STUDENTS.gpa%type;
    v_course_code COURSES.course_code%type;
begin
    :new.enrollment_date := nvl(:new.enrollment_date, sysdate);
    :new.status := nvl(:new.status, reg_constants_pkg.c_enrollment_active);

    begin
        select status, gpa
        into v_status, v_gpa
        from STUDENTS
        where student_id = :new.student_id;

        select course_code
        into v_course_code
        from COURSES
        where course_id = :new.course_id;
    exception
        when no_data_found then
            return;
    end;

    if v_status is null or v_status <> reg_constants_pkg.c_student_active then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :new.student_id || ' is ' || nvl(v_status, 'without status'));
    end if;

    if regexp_substr(v_course_code, '[0-9]') = reg_constants_pkg.c_level_500
       and (v_gpa is null or v_gpa < reg_constants_pkg.c_min_gpa_500) then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'student ' || :new.student_id || ' has GPA ' || nvl(to_char(v_gpa), 'none')
                                    || ' for ' || v_course_code);
    end if;
end;
/


create or replace trigger trg_enrollments_score
before insert or update of score, grade on ENROLLMENTS
for each row
begin
    if inserting or updating('SCORE') then
        if :new.score < reg_constants_pkg.c_score_min
           or :new.score > reg_constants_pkg.c_score_max then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                        'score ' || :new.score || ' must be between '
                                        || reg_constants_pkg.c_score_min || ' and ' || reg_constants_pkg.c_score_max);
        end if;

        :new.score := reg_util_pkg.round_score(:new.score);
        :new.grade := reg_util_pkg.letter_grade(:new.score);
    elsif updating('GRADE') then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :old.enrollment_id || ' grade ' || nvl(:old.grade, 'none')
                                    || ' -> ' || nvl(:new.grade, 'none'));
    end if;
end;
/


create or replace trigger trg_courses_protect
before delete or update of max_students on COURSES
for each row
declare
    v_count number;
begin
    if deleting then
        select count(*)
        into v_count
        from ENROLLMENTS
        where course_id = :old.course_id;

        if v_count > 0 then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :old.course_code || ' still has ' || v_count || ' enrollments');
        end if;
    elsif updating then
        select count(*)
        into v_count
        from ENROLLMENTS
        where course_id = :old.course_id
        and status = reg_constants_pkg.c_enrollment_active;

        if :new.max_students < v_count then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :old.course_code || ' has ' || v_count || ' Active enrollments, max_students '
                                        || :new.max_students || ' is too low');
        end if;
    end if;
end;
/

set serveroutput on
set linesize 200
set pagesize 100
column trigger_name format a32
column table_name format a12
column triggering_event format a28

select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
order by table_name, trigger_name;

select object_name, status
from user_objects
where object_type = 'TRIGGER'
order by object_name;

declare
    v_first STUDENTS.first_name%type;
    v_last  STUDENTS.last_name%type;
    v_email STUDENTS.email%type;
    v_status STUDENTS.status%type;
begin
    begin
        insert into STUDENTS (student_id, first_name, last_name, email)
        values (student_seq.nextval, '  jane ', ' DOE', 'Jane.Doe@Email.com');

        select first_name, last_name, email, status
        into v_first, v_last, v_email, v_status
        from STUDENTS
        where email = 'jane.doe@email.com';

        dbms_output.put_line('T1 clean insert  : ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
    exception
        when others then
            dbms_output.put_line('T1 clean insert  : FAIL ' || sqlerrm);
    end;

    begin
        update STUDENTS set email = 'bad-email' where student_id = 1001;
        dbms_output.put_line('T2 bad e-mail    : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T2 bad e-mail    : ' || sqlerrm);
    end;

    begin
        update ENROLLMENTS set grade = 'A' where enrollment_id = 5;
        dbms_output.put_line('T3 grade only    : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T3 grade only    : ' || sqlerrm);
    end;

    begin
        update ENROLLMENTS set score = 105 where enrollment_id = 5;
        dbms_output.put_line('T4 score 105     : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T4 score 105     : ' || sqlerrm);
    end;

    begin
        delete from COURSES where course_id = 101;
        dbms_output.put_line('T5 delete 101    : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T5 delete 101    : ' || sqlerrm);
    end;

    begin
        update COURSES set max_students = 2 where course_id = 115;
        dbms_output.put_line('T6 max 2 on 115  : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T6 max 2 on 115  : ' || sqlerrm);
    end;

    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1016, 110);
        dbms_output.put_line('T7 1016 in CS501 : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T7 1016 in CS501 : ' || sqlerrm);
    end;

    rollback;
    dbms_output.put_line('All test changes rolled back');
end;
/
