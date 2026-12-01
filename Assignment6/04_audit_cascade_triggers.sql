-- ===========================================
-- script  : audit_cascade_triggers
-- purpose : audit enrollment changes, cascade status, capacity and maintenance controls
-- rules   : r4, r7-r10
-- public  : trg_enrollments_audit, trg_students_status_cascade, trg_courses_capacity, trg_maintenance
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace trigger trg_enrollments_audit after insert or
update or delete
on enrollments
for each row
begin
    if inserting then
        insert
        into enrollment_audit(audit_id,enrollment_id,student_id,course_id,action,new_status,new_score,new_grade)
        values(enrollment_audit_seq.nextval,:new.enrollment_id,:new.student_id,:new.course_id,'I',:new.status,:new.score,:new.grade);
    elsif updating then
        insert
        into enrollment_audit(audit_id,enrollment_id,student_id,course_id,action,old_status,new_status,old_score,new_score,old_grade,new_grade)
        values(enrollment_audit_seq.nextval,:new.enrollment_id,:new.student_id,:new.course_id,'U',
        :old.status,:new.status,:old.score,:new.score,:old.grade,:new.grade);
    elsif deleting then
        insert
        into enrollment_audit(audit_id,enrollment_id,student_id,course_id,action,old_status,old_score,old_grade)
        values(enrollment_audit_seq.nextval,:old.enrollment_id,:old.student_id,:old.course_id,'D',
        :old.status,:old.score,:old.grade);
    end if;
end;
/

-- TRIGGER trg_students_status_cascade | STUDENTS | AFTER ROW | UPDATE OF status | R8
create or replace trigger trg_students_status_cascade after
update of status
on students
for each row
when (old.status='Active' and new.status<>'Active')
begin
    update enrollments
    set status='Dropped'
    where student_id=:new.student_id and status='Active';
    dbms_output.put_line('Dropped enrollments: '||sql%rowcount);
end;
/

-- TRIGGER trg_enrollments_capacity | ENROLLMENTS | AFTER STATEMENT | INSERT OR UPDATE OF status | R3

-- Statement level avoids querying the mutating ENROLLMENTS table from a row trigger.
create or replace trigger trg_enrollments_capacity after insert or
update of status
on enrollments
begin
    for r in (select c.course_code,c.max_students,count(*) active_count
    from courses c
    join enrollments e
    on e.course_id=c.course_id and e.status='Active'
    group by c.course_code,c.max_students having count(*)>c.max_students)
    loop
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
        r.course_code||' has '||r.active_count||' of '||r.max_students);
    end loop;
end;
/

-- TRIGGER trg_enrollments_maintenance | ENROLLMENTS | BEFORE STATEMENT | INSERT OR UPDATE OR DELETE | R10
create or replace trigger trg_enrollments_maintenance before insert or
update or delete
on enrollments
begin
    if trg_support_pkg.is_maintenance_mode then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,'ENROLLMENTS locked');
    end if;
end;
/
