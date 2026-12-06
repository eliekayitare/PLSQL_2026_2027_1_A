set serveroutput on size unlimited

-- PACKAGE : report_pkg
-- Purpose : tuition amounts, student transcripts, course reports and the
--           enrollment audit report (read only)
-- Public  : tuition_for_student, tuition_for_credits, student_transcript,
--           course_report, audit_report (new in Assignment 6)
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
create or replace package report_pkg is

  function tuition_for_student (p_student_id in number) return number;

  function tuition_for_credits (p_credits in number) return number;

  procedure student_transcript (p_student_id in number);

  procedure course_report (p_department in varchar2 default null);

  procedure audit_report (p_since in timestamp default trunc(systimestamp));

end report_pkg;
/

create or replace package body report_pkg is

  -- Purpose: tuition for a number of credits
  -- Params : p_credits
  -- Rules  : R10
  function tuition_for_credits (p_credits in number) return number is
  begin
    return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  end tuition_for_credits;

  -- Purpose: tuition for a student's Active courses (uses tuition_for_credits)
  -- Params : p_student_id
  -- Rules  : R10
  function tuition_for_student (p_student_id in number) return number is
    v_credits number;
  begin
    select nvl(sum(c.credits), 0)
      into v_credits
      from enrollments e
      join courses     c on c.course_id = e.course_id
     where e.student_id = p_student_id
       and e.status     = reg_constants_pkg.c_enroll_active;

    return tuition_for_credits(v_credits);
  end tuition_for_student;

  -- Purpose: prints each course of the student, then GPA, credits and tuition
  -- Params : p_student_id
  -- Rules  : R6, R10
  procedure student_transcript (p_student_id in number) is
    v_gpa     students.gpa%type;
    v_credits number := 0;
    v_courses pls_integer := 0;
  begin
    begin
      select gpa
        into v_gpa
        from students
       where student_id = p_student_id;
    exception
      when no_data_found then
        dbms_output.put_line('Transcript: ' || reg_constants_pkg.c_unknown_student
                             || ' (' || p_student_id || ')');
        return;
    end;

    dbms_output.put_line('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                         || ' (' || p_student_id || ') =====');

    for r in (select c.course_code, c.course_name, c.credits,
                     e.score, e.status
                from enrollments e
                join courses     c on c.course_id = e.course_id
               where e.student_id = p_student_id
               order by c.course_code) loop

      dbms_output.put_line(rpad(r.course_code, 8)
                           || rpad(r.course_name, 35)
                           || rpad(r.credits || ' cr', 7)
                           || rpad(nvl(to_char(r.score), reg_constants_pkg.c_not_graded), 12)
                           || nvl(reg_util_pkg.letter_grade(r.score), '-')
                           || '  [' || r.status || ']');

      v_courses := v_courses + 1;
      if r.status = reg_constants_pkg.c_enroll_active then
        v_credits := v_credits + nvl(r.credits, 0);
      end if;
    end loop;

    if v_courses = 0 then
      dbms_output.put_line('(no enrollments)');
    end if;

    dbms_output.put_line('GPA           : '
                         || nvl(to_char(v_gpa, reg_constants_pkg.c_gpa_format), 'n/a'));
    dbms_output.put_line('Active credits: ' || v_credits);
    dbms_output.put_line('Tuition       : '
                         || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  end student_transcript;

  -- Purpose: prints seats left and grade counts for each course of a department (all if NULL)
  -- Params : p_department
  -- Rules  : R3, R6
  procedure course_report (p_department in varchar2 default null) is
    cursor c_courses is
      select course_id, course_code, course_name, department
        from courses
       where p_department is null
          or department = p_department
       order by department, course_code;

    cursor c_enrollments (cp_course_id courses.course_id%type) is
      select score
        from enrollments
       where course_id = cp_course_id;

    v_course   c_courses%rowtype;
    v_a        pls_integer;
    v_b        pls_integer;
    v_c        pls_integer;
    v_d        pls_integer;
    v_f        pls_integer;
    v_ungraded pls_integer;
    v_found    pls_integer := 0;
  begin
    dbms_output.put_line('===== Course report: '
                         || nvl(p_department, 'All departments') || ' =====');

    open c_courses;
    loop
      fetch c_courses into v_course;
      exit when c_courses%notfound;

      v_found := v_found + 1;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      for r in c_enrollments(v_course.course_id) loop
        case reg_util_pkg.letter_grade(r.score)
          when reg_constants_pkg.c_grade_a then v_a := v_a + 1;
          when reg_constants_pkg.c_grade_b then v_b := v_b + 1;
          when reg_constants_pkg.c_grade_c then v_c := v_c + 1;
          when reg_constants_pkg.c_grade_d then v_d := v_d + 1;
          when reg_constants_pkg.c_grade_f then v_f := v_f + 1;
          else v_ungraded := v_ungraded + 1;
        end case;
      end loop;

      dbms_output.put_line(rpad(v_course.course_code, 8) || v_course.course_name
                           || ' (' || v_course.department || ')');
      dbms_output.put_line('   Seats left: ' || reg_util_pkg.seats_left(v_course.course_id)
                           || ' | A: ' || v_a || '  B: ' || v_b || '  C: ' || v_c
                           || '  D: ' || v_d || '  F: ' || v_f
                           || '  Ungraded: ' || v_ungraded);
    end loop;
    close c_courses;

    if v_found = 0 then
      dbms_output.put_line('No courses found for this department.');
    end if;
  exception
    when others then
      if c_courses%isopen then
        close c_courses;
      end if;
      raise;
  end course_report;

  -- Purpose: prints every audited enrollment since p_since and its changes in order,
  --          then how many inserts, updates and deletes were reported
  -- Params : p_since
  -- Rules  : R7
  procedure audit_report (p_since in timestamp default trunc(systimestamp)) is
    cursor c_audited is
      select a.enrollment_id, a.student_id, c.course_code
        from (select distinct enrollment_id, student_id, course_id
                from enrollment_audit
               where changed_at >= p_since) a
        left join courses c on c.course_id = a.course_id
       order by a.enrollment_id;

    cursor c_changes (p_enrollment_id enrollment_audit.enrollment_id%type) is
      select action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
        from enrollment_audit
       where enrollment_id = p_enrollment_id
         and changed_at   >= p_since
       order by changed_at, audit_id;

    c_none constant varchar2(1) := '-';

    v_enr     c_audited%rowtype;
    v_line    varchar2(400);
    v_inserts pls_integer := 0;
    v_updates pls_integer := 0;
    v_deletes pls_integer := 0;
  begin
    dbms_output.put_line('===== Audit report since '
                         || to_char(p_since, reg_constants_pkg.c_time_format) || ' =====');

    open c_audited;
    loop
      fetch c_audited into v_enr;
      exit when c_audited%notfound;

      dbms_output.put_line('Enrollment ' || v_enr.enrollment_id
                           || ' | ' || reg_util_pkg.student_name(v_enr.student_id)
                           || ' | ' || nvl(v_enr.course_code, c_none));

      for r in c_changes(v_enr.enrollment_id) loop
        v_line := '  ' || r.action
                  || ' | score ' || nvl(to_char(r.old_score), c_none)
                  || ' -> '      || nvl(to_char(r.new_score), c_none)
                  || ' | grade ' || nvl(r.old_grade, c_none)
                  || ' -> '      || nvl(r.new_grade, c_none);

        -- the status part is only shown when the status changed
        if nvl(r.old_status, c_none) <> nvl(r.new_status, c_none) then
          v_line := v_line || ' | status ' || nvl(r.old_status, c_none)
                           || ' -> '       || nvl(r.new_status, c_none);
        end if;

        dbms_output.put_line(v_line || ' | by ' || r.changed_by
                             || ' at ' || to_char(r.changed_at, 'HH24:MI:SS'));

        case r.action
          when trg_support_pkg.c_action_insert then v_inserts := v_inserts + 1;
          when trg_support_pkg.c_action_update then v_updates := v_updates + 1;
          when trg_support_pkg.c_action_delete then v_deletes := v_deletes + 1;
        end case;
      end loop;
    end loop;
    close c_audited;

    if v_inserts + v_updates + v_deletes = 0 then
      dbms_output.put_line('No audit rows since then.');
    end if;

    dbms_output.put_line('Inserts: ' || v_inserts
                         || ' | Updates: ' || v_updates
                         || ' | Deletes: ' || v_deletes);
  exception
    when others then
      if c_audited%isopen then
        close c_audited;
      end if;
      raise;
  end audit_report;

end report_pkg;
/

show errors package body report_pkg

select object_name, object_type, status
  from user_objects
 where object_name = 'REPORT_PKG'
 order by object_type;

-- quick check: two audited changes, the report, then everything is undone
declare
  v_start timestamp := systimestamp;
begin
  update enrollments
     set score = score
   where enrollment_id = (select min(enrollment_id)
                            from enrollments
                           where score is not null);

  update enrollments
     set status = status
   where enrollment_id = (select max(enrollment_id) from enrollments);

  report_pkg.audit_report(v_start);
end;
/

rollback;

-- with no rows since now, the report says so
begin
  report_pkg.audit_report(systimestamp);
end;
/
