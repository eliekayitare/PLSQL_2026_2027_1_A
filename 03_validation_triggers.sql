-- script  : 03_validation_triggers.sql
-- phase   : 2 - row-level validation triggers (BEFORE)
-- author  : Alliance | id: 28756
-- ===========================================
set serveroutput on size unlimited

begin
  for t in (select trigger_name
              from user_triggers
             where trigger_name in ('TRG_ENROLLMENTS_AUDIT',
                                    'TRG_STUDENTS_STATUS_CASCADE',
                                    'TRG_ENROLLMENTS_CAPACITY',
                                    'TRG_ENROLLMENTS_MAINTENANCE',
                                    'TRG_EXPERIMENT_CAPACITY'))
  loop
    execute immediate 'drop trigger ' || t.trigger_name;
    dbms_output.put_line('dropped old trigger ' || t.trigger_name);
  end loop;
end;
/

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : clean names and e-mail, default the status, reject bad e-mail or status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Alliance | ID: 28756
-- ===========================================
create or replace trigger trg_students_validate
  before insert or update on students
  for each row
declare
  v_at  pls_integer;
  v_dot pls_integer;
begin
  -- names trimmed and in proper case, e-mail trimmed and in lower case
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));

  -- a missing status becomes Active
  if :new.status is null then
    :new.status := reg_constants_pkg.c_student_active;
  end if;

  -- the status must be one of the four allowed values
  if :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'status ''' || :new.status || ''' is not allowed');
  end if;

  -- the e-mail needs an '@' that is not the first character and a '.' after it
  -- (a null e-mail is left alone: the column decides if it is required)
  if :new.email is not null then
    v_at  := instr(:new.email, '@');
    v_dot := case when v_at > 0 then instr(:new.email, '.', v_at) else 0 end;
    if v_at < 2 or v_dot <= v_at + 1 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                  'e-mail ''' || :new.email || ''' is not valid');
    end if;
  end if;
end trg_students_validate;
/

show errors

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : default date and status, reject inactive students and low GPA
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Alliance | ID: 28756
-- ===========================================
create or replace trigger trg_enrollments_before_insert
  before insert on enrollments
  for each row
declare
  -- first digit of the course number that marks the advanced level
  c_advanced_level constant varchar2(1) := '5';
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
begin
  -- r2: defaults
  :new.enrollment_date := nvl(:new.enrollment_date, trunc(sysdate));
  :new.status          := nvl(:new.status, reg_constants_pkg.c_enroll_active);

  -- the foreign keys reject unknown students and courses, so a missing
  -- row is simply skipped here
  begin
    select status, gpa
      into v_status, v_gpa
      from students
     where student_id = :new.student_id;

    select course_code
      into v_code
      from courses
     where course_id = :new.course_id;
  exception
    when no_data_found then
      return;
  end;

  -- r3: only active students
  if v_status is null or v_status <> reg_constants_pkg.c_student_active then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :new.student_id || ' is ' || nvl(v_status, 'NULL'));
  end if;

  -- r11: 500-level courses need a minimum gpa
  if substr(regexp_substr(v_code, '[0-9]+'), 1, 1) = c_advanced_level
     and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_code || ' needs ' || reg_constants_pkg.c_min_gpa_500
                                || ', student ' || :new.student_id || ' has '
                                || nvl(to_char(v_gpa), 'no gpa'));
  end if;
end trg_enrollments_before_insert;
/

show errors

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : validate and round the score, always derive the grade from it
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Alliance | ID: 28756
-- ===========================================
-- the two before-insert row triggers do not depend on each other (one sets the
-- date and status, the other the score and grade), so no follows clause is used:
-- a follows clause would make this trigger depend on the other trigger and
-- invalidate it every time that one is re-created
create or replace trigger trg_enrollments_score
  before insert or update of score, grade on enrollments
  for each row
begin
  -- r6: a grade can only change through the score
  -- (null-safe comparison: is distinct from is not accepted in plsql here)
  if updating('GRADE') and not updating('SCORE')
     and nvl(:new.grade, '~') <> nvl(:old.grade, '~') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :old.enrollment_id
                                || ': change the score, not the grade');
  end if;

  if inserting and :new.score is null and :new.grade is not null then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'a grade cannot be inserted without a score');
  end if;

  -- r5: the score must be between 0 and 100
  if :new.score is not null
     and (:new.score < reg_constants_pkg.c_score_min
          or :new.score > reg_constants_pkg.c_score_max) then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                'score ' || :new.score || ' is outside '
                                || reg_constants_pkg.c_score_min || ' to '
                                || reg_constants_pkg.c_score_max);
  end if;

  -- r5: round the score and derive the grade (null score gives null grade)
  :new.score := reg_util_pkg.round_score(:new.score);
  :new.grade := reg_util_pkg.letter_grade(:new.score);
end trg_enrollments_score;
/

show errors

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : protect courses that are in use and capacity that is too low
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Alliance | ID: 28756
-- ===========================================
create or replace trigger trg_courses_protect
  before delete or update of max_students on courses
  for each row
declare
  v_count pls_integer;
begin
  if deleting then
    -- a course with any enrollment cannot be deleted
    select count(*)
      into v_count
      from enrollments
     where course_id = :old.course_id;

    if v_count > 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :old.course_code || ' still has ' || v_count || ' enrollments');
    end if;

  elsif updating then
    -- the new capacity may not be lower than the active enrollments
    select count(*)
      into v_count
      from enrollments
     where course_id = :old.course_id
       and status    = reg_constants_pkg.c_enroll_active;

    if :new.max_students < v_count then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :old.course_code || ' has ' || v_count
                                  || ' Active enrollments, new capacity is '
                                  || :new.max_students);
    end if;
  end if;
end trg_courses_protect;
/

show errors

-- check: every trigger must be valid here (the list must be empty)
select object_name, status
  from user_objects
 where object_type = 'TRIGGER'
   and status <> 'VALID';
select name, line, position, text
  from user_errors
 where type = 'TRIGGER'
 order by name, sequence;

-- ===========================================
-- quick test of phase 2 with plain sql (everything is rolled back at the end)
-- the full go-live test is script 06
-- ===========================================
set serveroutput on size unlimited
declare
  v_id     number;
  v_first  students.first_name%type;
  v_last   students.last_name%type;
  v_email  students.email%type;
  v_status students.status%type;
  v_date   enrollments.enrollment_date%type;
  v_estat  enrollments.status%type;
  v_score  enrollments.score%type;
  v_grade  enrollments.grade%type;

  procedure check_error(p_test in varchar2, p_expected in pls_integer) is
  begin
    -- print only the first line of the message (the rest is the call stack)
    dbms_output.put_line(p_test || ': ' || case when sqlcode = p_expected then 'PASS' else 'FAIL' end
                         || ' - ' || substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
  end check_error;
begin
  -- r1: cleaning and default status
  insert into students (student_id, first_name, last_name, email)
  values (student_seq.nextval, ' jane ', ' DOE', 'Jane.Doe@Email.com')
  returning student_id into v_id;
  select first_name, last_name, email, status
    into v_first, v_last, v_email, v_status
    from students where student_id = v_id;
  dbms_output.put_line('T1 stored as: ' || v_first || ' / ' || v_last || ' / ' || v_email
                       || ' / ' || v_status);

  -- r1: invalid e-mail
  begin
    insert into students (student_id, first_name, last_name, email)
    values (student_seq.nextval, 'Bad', 'Mail', 'jane.doe-at-email');
    dbms_output.put_line('T2: FAIL - no error');
  exception when others then check_error('T2', trg_support_pkg.c_err_invalid_student);
  end;

  -- r1: invalid status
  begin
    update students set status = 'Expelled' where student_id = 1001;
    dbms_output.put_line('T3: FAIL - no error');
  exception when others then check_error('T3', trg_support_pkg.c_err_invalid_student);
  end;

  -- r11: gpa too low for a 500-level course
  begin
    insert into enrollments (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1016, 110);
    dbms_output.put_line('T4: FAIL - no error');
  exception when others then check_error('T4', trg_support_pkg.c_err_gpa_too_low);
  end;

  -- r2: defaults for date and status
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, 1010, 103)
  returning enrollment_id into v_id;
  select enrollment_date, status into v_date, v_estat
    from enrollments where enrollment_id = v_id;
  dbms_output.put_line('T5 stored as: ' || to_char(v_date, 'yyyy-mm-dd') || ' / ' || v_estat);

  -- r5: score is rounded and the grade is derived
  update enrollments set score = 87.3 where enrollment_id = v_id;
  select score, grade into v_score, v_grade from enrollments where enrollment_id = v_id;
  dbms_output.put_line('T6 stored as: ' || v_score || ' / ' || v_grade);

  -- r6: grade changed on its own
  begin
    update enrollments set grade = 'A' where enrollment_id = v_id;
    dbms_output.put_line('T7: FAIL - no error');
  exception when others then check_error('T7', trg_support_pkg.c_err_grade_change);
  end;

  -- r5: score out of range
  begin
    update enrollments set score = 105 where enrollment_id = v_id;
    dbms_output.put_line('T8: FAIL - no error');
  exception when others then check_error('T8', trg_support_pkg.c_err_invalid_score);
  end;

  -- r9: delete a course that has enrollments
  begin
    delete from courses where course_id = 101;
    dbms_output.put_line('T9: FAIL - no error');
  exception when others then check_error('T9', trg_support_pkg.c_err_course_in_use);
  end;

  -- r9: capacity below the active enrollments
  begin
    update courses set max_students = 0 where course_id = 103;
    dbms_output.put_line('T10: FAIL - no error');
  exception when others then check_error('T10', trg_support_pkg.c_err_capacity_too_low);
  end;

  rollback;
end;
/