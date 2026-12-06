set serveroutput on size unlimited

-- PACKAGE : report_pkg
-- Purpose : tuition amounts, student transcripts and course reports (read only)
-- Public  : tuition_for_student, tuition_for_credits, student_transcript, course_report
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
create or replace package report_pkg is

  function tuition_for_student (p_student_id in number) return number;

  function tuition_for_credits (p_credits in number) return number;

  procedure student_transcript (p_student_id in number);

  procedure course_report (p_department in varchar2 default null);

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

end report_pkg;
/

show errors package body report_pkg

select s.student_id,
       reg_util_pkg.student_name(s.student_id)            as full_name,
       report_pkg.tuition_for_student(s.student_id)       as pkg_tuition,
       b.baseline_tuition,
       report_pkg.tuition_for_student(s.student_id)
         - b.baseline_tuition                             as difference,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) as pkg_tuition_text
  from students s
  join (select s2.student_id,
               nvl(sum(c.credits), 0) * 150000 as baseline_tuition
          from students s2
          left join enrollments e on e.student_id = s2.student_id
                                 and e.status     = 'Active'
          left join courses     c on c.course_id  = e.course_id
         group by s2.student_id) b
    on b.student_id = s.student_id
 where s.student_id between 1001 and 1010
 order by s.student_id;

begin
  report_pkg.student_transcript(1001);
  report_pkg.student_transcript(1010);
  report_pkg.student_transcript(9999);
end;
/

begin
  report_pkg.course_report('Computer Science');
  report_pkg.course_report(p_department => 'English');
  report_pkg.course_report;
end;
/
