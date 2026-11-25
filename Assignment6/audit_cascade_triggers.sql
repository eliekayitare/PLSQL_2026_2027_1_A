-- purpose: record enrollment changes, table: enrollments, events: insert, update, delete, rules: R7, timing: after, level: row


create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row

DECLARE

    v_action char(1);

begin

    if inserting then

        v_action := 'I';

    elsif updating then

        v_action := 'U';

    elsif deleting then

        v_action := 'D';

    end if;


    insert into enrollment_audit (
        audit_id,
        enrollment_id,
        student_id,
        course_id,
        action,
        old_status,
        new_status,
        old_score,
        new_score,
        old_grade,
        new_grade,
        changed_by,
        changed_at
    )

    values (
        enrollment_audit_seq.nextval,
        nvl(:new.enrollment_id, :old.enrollment_id),
        nvl(:new.student_id, :old.student_id),
        nvl(:new.course_id, :old.course_id),
        v_action,
        :old.status,
        :new.status,
        :old.score,
        :new.score,
        :old.grade,
        :new.grade,
        user,
        systimestamp
    );


end;


/

-- purpose: drop active enrollments when student becomes inactive, table: students, events: update of status, rules: R8, timing: after, level: row
create or replace trigger trg_students_status_cascade
after update of status on students
for each row

when (old.status = 'Active' and new.status != 'Active')

begin

    update enrollments
    set status = 'Dropped'
    where student_id = :new.student_id
    and status = 'Active';

    dbms_output.put_line('Enrollments dropped: ' || sql%rowcount);
end;
/


-- purpose: prevent course overcapacity, table: enrollments, events: insert, update of status, rules: R4, timing: after, level: statement

create or replace trigger trg_enrollments_capacity

after insert or update of status on enrollments

begin


    for rec in (

        select c.course_code,

               c.max_students,
               count(e.enrollment_id) as active_students
        from courses c
        join enrollments e
        on c.course_id = e.course_id
        where e.status = 'Active'

        group by c.course_id, c.course_code, c.max_students

        having count(e.enrollment_id) > c.max_students

    )
    loop

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            rec.course_code
        );

    end loop;

end;
/
-- purpose: block enrollment changes during maintenance, table: enrollments, events: insert, update, delete, rules: R10, timing: before, level: statement

create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments

begin

    --checks maintenance mode once for whole statement

    if trg_support_pkg.is_maintenance_mode then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode
        );

    end if;
end;
/