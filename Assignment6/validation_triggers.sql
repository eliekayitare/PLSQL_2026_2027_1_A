-- purpose: validate student information, table: students, events: insert or update,rule: R1,timing: before, level: row

create or replace trigger trg_students_validate
before insert or update on students
for each row

begin

    :new.first_name := initcap(trim(:new.first_name));
    :new.last_name := initcap(trim(:new.last_name));
    :new.email := lower(trim(:new.email));
end;


/


-- purpose: validate new enrollments, table: enrollments, events: insert, rules: R2, R3, R11, timing: before, level: row

create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row

DECLARE

    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;

begin

    if :new.enrollment_date is null then
        :new.enrollment_date := trunc(sysdate);
    end if;


    if :new.status is null then
        :new.status := 'Active';
    end if;


    select status, gpa
    into v_status, v_gpa
    from students
    where student_id = :new.student_id;


    select course_code
    into v_course_code
    from courses
    where course_id = :new.course_id;


    if v_status != 'Active' then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active
        );

    end if;


    if regexp_like(v_course_code, '5[0-9]{2}$')
        and nvl(v_gpa, 0) < 3.0 then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low
        );

    end if;

exception
    when no_data_found then
        null;

end;
/

-- purpose: validate scores and grades, table: enrollments, events: insert or update of score; grade, rules: R5, R6, timing: before, level: row

create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row

begin

    if updating('GRADE') and not updating('SCORE') then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change
        );

    end if;


    if :new.score < 0 or :new.score > 100 then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score
        );

    end if;


    :new.score := reg_util_pkg.round_score(:new.score);

    :new.grade := reg_util_pkg.letter_grade(:new.score);


end;
/
-- purpose: protect courses, table: courses, events: delete or update of max_students, rules: R9, timing: before, level: row

create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row

DECLARE

    v_count number;

begin

    if deleting then

        select count(*)
        into v_count
        from enrollments
        where course_id = :old.course_id;


        if v_count > 0 then

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use
            );

        end if;


    elsif updating then

        select count(*)
        into v_count
        from enrollments
        where course_id = :old.course_id
        and status = 'Active';


        if :new.max_students < v_count then

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low
            );

        end if;

    end if;


end;
/