-- ===========================================
-- package : report_pkg
-- purpose : tuition (r10), student transcript and course report
-- public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- author  : [Alliance] | id: [28756]
-- ===========================================

create or replace package report_pkg as

  function tuition_for_credits(p_credits in number) return number;

  function tuition_for_student(p_student_id in number) return number;

  procedure student_transcript(p_student_id in number);

  procedure course_report(p_department in varchar2 default null);

end report_pkg;
/

show errors

create or replace package body report_pkg as

  -- ---------------------------------------------------------
  -- tuition_for_credits
  -- purpose : tuition for a number of credits
  -- params  : p_credits (in)
  -- rules   : r10 - rate comes from reg_constants_pkg
  -- ---------------------------------------------------------
  function tuition_for_credits(p_credits in number) return number is
  begin
    return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  end tuition_for_credits;

  -- ---------------------------------------------------------
  -- tuition_for_student
  -- purpose : tuition over the student's active enrollments
  -- params  : p_student_id (in)
  -- rules   : r10; calls tuition_for_credits; changes no data
  -- ---------------------------------------------------------
  function tuition_for_student(p_student_id in number) return number is
    v_credits number;
  begin
    select nvl(sum(c.credits), 0)
      into v_credits
      from enrollments e
      join courses c on c.course_id = e.course_id
     where e.student_id = p_student_id
       and e.status     = reg_constants_pkg.c_enroll_active;

    return tuition_for_credits(v_credits);
  end tuition_for_student;

  -- ---------------------------------------------------------
  -- student_transcript
  -- purpose : one line per course, then gpa, credits and tuition
  -- params  : p_student_id (in)
  -- rules   : r6 (grade from score), r7 (gpa as stored), r10
  -- ---------------------------------------------------------
  procedure student_transcript(p_student_id in number) is
    v_gpa     students.gpa%type;
    v_credits number := 0;
  begin
    begin
      select gpa
        into v_gpa
        from students
       where student_id = p_student_id;
    exception
      when no_data_found then
        dbms_output.put_line('Unknown student: ' || p_student_id);
        return;
    end;

    dbms_output.put_line('transcript for '
                         || reg_util_pkg.student_name(p_student_id)
                         || ' (id ' || p_student_id || ')');
    dbms_output.put_line(rpad('code', 8) || rpad('course name', 32)
                         || rpad('credits', 9) || rpad('score', 12) || 'grade');

    for r in (select c.course_code, c.course_name, c.credits,
                     e.score, e.status
                from enrollments e
                join courses c on c.course_id = e.course_id
               where e.student_id = p_student_id
               order by c.course_code)
    loop
      dbms_output.put_line(
        rpad(r.course_code, 8)
        || rpad(r.course_name, 32)
        || rpad(to_char(r.credits), 9)
        || rpad(nvl(to_char(r.score, 'fm990.0'), 'Not graded'), 12)
        || nvl(reg_util_pkg.letter_grade(r.score), '-'));

      if r.status = reg_constants_pkg.c_enroll_active then
        v_credits := v_credits + nvl(r.credits, 0);
      end if;
    end loop;

    dbms_output.put_line('gpa           : '
                         || nvl(to_char(v_gpa, 'fm0.00'), 'n/a'));
    dbms_output.put_line('total credits : ' || v_credits);
    dbms_output.put_line('tuition       : '
                         || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  end student_transcript;

  -- ---------------------------------------------------------
  -- course_report
  -- purpose : seats left and grade distribution per course
  -- params  : p_department (in) - null means all departments
  -- rules   : r3 (seats), r6 (letter_grade); outer cursor with
  --           open/fetch/close, inner cursor with a parameter
  -- ---------------------------------------------------------
  procedure course_report(p_department in varchar2 default null) is
    cursor c_courses is
      select course_id, course_code, course_name, department
        from courses
       where p_department is null
          or upper(department) = upper(trim(p_department))
       order by department, course_code;

    cursor c_enr(p_course_id number) is
      select score
        from enrollments
       where course_id = p_course_id;

    v_course     c_courses%rowtype;
    v_score      enrollments.score%type;
    v_last_dept  courses.department%type := null;
    v_a pls_integer; v_b pls_integer; v_c pls_integer;
    v_d pls_integer; v_f pls_integer; v_ungraded pls_integer;
    v_found      boolean := false;
  begin
    open c_courses;
    loop
      fetch c_courses into v_course;
      exit when c_courses%notfound;
      v_found := true;

      if v_last_dept is null or v_course.department <> v_last_dept then
        dbms_output.put_line('=== ' || v_course.department || ' ===');
        dbms_output.put_line(rpad('code', 8) || rpad('seats left', 12)
                             || rpad('A', 4) || rpad('B', 4) || rpad('C', 4)
                             || rpad('D', 4) || rpad('F', 4) || 'ungraded');
        v_last_dept := v_course.department;
      end if;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      open c_enr(v_course.course_id);
      loop
        fetch c_enr into v_score;
        exit when c_enr%notfound;

        case reg_util_pkg.letter_grade(v_score)
          when 'A' then v_a := v_a + 1;
          when 'B' then v_b := v_b + 1;
          when 'C' then v_c := v_c + 1;
          when 'D' then v_d := v_d + 1;
          when 'F' then v_f := v_f + 1;
          else v_ungraded := v_ungraded + 1;
        end case;
      end loop;
      close c_enr;

      dbms_output.put_line(
        rpad(v_course.course_code, 8)
        || rpad(nvl(to_char(reg_util_pkg.seats_left(v_course.course_id)), 'n/a'), 12)
        || rpad(to_char(v_a), 4) || rpad(to_char(v_b), 4)
        || rpad(to_char(v_c), 4) || rpad(to_char(v_d), 4)
        || rpad(to_char(v_f), 4) || v_ungraded);
    end loop;
    close c_courses;

    if not v_found then
      dbms_output.put_line('no courses found for department: '
                           || nvl(p_department, 'all'));
    end if;
  end course_report;

end report_pkg;
/

show errors

-- ===========================================
-- 4.1 tuition for students 1001-1010 using the package
-- ===========================================
select s.student_id,
       reg_util_pkg.student_name(s.student_id)      as full_name,
       report_pkg.tuition_for_student(s.student_id) as tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) as tuition_text
  from students s
 where s.student_id between 1001 and 1010
 order by s.student_id;

-- comparison with the phase 0 baseline: no rows returned means they agree
select student_id, tuition
  from (select s.student_id,
               nvl(sum(c.credits), 0) * 150000 as tuition
          from students s
          left join enrollments e on e.student_id = s.student_id and e.status = 'Active'
          left join courses c     on c.course_id  = e.course_id
         where s.student_id between 1001 and 1010
         group by s.student_id)
minus
select s.student_id, report_pkg.tuition_for_student(s.student_id)
  from students s
 where s.student_id between 1001 and 1010;

select student_id, tuition
  from (select s.student_id, report_pkg.tuition_for_student(s.student_id) as tuition
          from students s
         where s.student_id between 1001 and 1010)
minus
select student_id, tuition
  from (select s.student_id,
               nvl(sum(c.credits), 0) * 150000 as tuition
          from students s
          left join enrollments e on e.student_id = s.student_id and e.status = 'Active'
          left join courses c     on c.course_id  = e.course_id
         where s.student_id between 1001 and 1010
         group by s.student_id);

-- ===========================================
-- 4.2 and 4.3 run the reports 
-- ===========================================
set serveroutput on size unlimited

begin
  report_pkg.student_transcript(1001);
  dbms_output.put_line(' ');
  report_pkg.student_transcript(1010);
  dbms_output.put_line(' ');
  report_pkg.student_transcript(999999);
end;
/

begin
  report_pkg.course_report('Computer Science');
end;
/

begin
  report_pkg.course_report;
end;
/