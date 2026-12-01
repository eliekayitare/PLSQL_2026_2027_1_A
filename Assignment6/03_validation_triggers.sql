-- ===========================================
-- script  : validation_triggers
-- purpose : enforce row-level student, enrollment, score and course rules
-- rules   : r1-r6, r9, r11
-- public  : trg_students_validate, trg_enrollments_before_insert, trg_scores_validate, trg_courses_protect
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace trigger trg_students_validate before insert or
update
on students
for each row
begin
    :new.first_name:=initcap(trim(:new.first_name));
    :new.last_name:=initcap(trim(:new.last_name));
    :new.email:=lower(trim(:new.email));
    if :new.status is null then
        :new.status:='Active';
    end if;
if :new.email is null or instr(:new.email,'@')<=1
or instr(:new.email,'.',instr(:new.email,'@'))=0
or :new.status not in ('Active','Inactive','Suspended','Graduated') then
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,'email or status invalid');
end if;
end;
/

-- TRIGGER trg_enrollments_before_insert | ENROLLMENTS | BEFORE ROW | INSERT | R2,R3,R11
create or replace trigger trg_enrollments_before_insert before insert
on enrollments
for each row
declare st students.status%type;
    gp students.gpa%type;
    cd courses.course_code%type;
    begin
        if :new.enrollment_date is null then
            :new.enrollment_date:=sysdate;
        end if;
    if :new.status is null then
        :new.status:='Active';
    end if;
select status,gpa
into st,gp
from students
where student_id=:new.student_id;
select course_code
into cd
from courses
where course_id=:new.course_id;
if st<>'Active' then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,to_char(:new.student_id));
end if;
if regexp_like(upper(cd), '^[A-Z]{2}5[0-9]{2}$') and nvl(gp,0)<reg_constants_pkg.c_gpa_500_min then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,cd);
end if;
end;
/

-- TRIGGER trg_enrollments_score | ENROLLMENTS | BEFORE ROW | INSERT OR UPDATE OF score,grade | R5,R6
create or replace trigger trg_enrollments_score before insert or
update of score,grade
on enrollments
for each row
begin
    if updating('GRADE') and not updating('SCORE') then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,'update score instead');
    end if;
if :new.score is not null then
    if :new.score<reg_constants_pkg.c_score_min or :new.score>reg_constants_pkg.c_score_max then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,to_char(:new.score));
    end if;
:new.score:=reg_util_pkg.round_score(:new.score);
:new.grade:=reg_util_pkg.letter_grade(:new.score);
else
    :new.grade:=null;
end if;
end;
/

-- TRIGGER trg_courses_protect | COURSES | BEFORE ROW | DELETE OR UPDATE OF max_students | R9
create or replace trigger trg_courses_protect before delete or
update of max_students
on courses
for each row
declare n number;
    begin
        if deleting then
            select count(*)
            into n
            from enrollments
            where course_id=:old.course_id;
            if n>0 then
                trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,:old.course_code);
            end if;
    elsif updating('MAX_STUDENTS') then
        select count(*)
        into n
        from enrollments
        where course_id=:old.course_id and status='Active';
        if :new.max_students<n then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,:old.course_code);
        end if;
end if;
end;
/
